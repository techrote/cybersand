use super::*;

fn soft_state(w: &PhysicsWorld) -> Value {
    let mut mass = 0.0;
    let mut momentum = Vector::ZERO;
    let mut angular_momentum = 0.0;
    let mut kinetic = 0.0;
    let mut particle_count = 0;
    let mut edge_count = 0;
    let mut cell_count = 0;
    let mut finite = true;
    let mut pieces = Vec::new();
    for (handle, body) in w.soft_bodies.iter() {
        let mut positions = Vec::new();
        for particle in body.particles() {
            let m = particle.mass();
            let pos = particle.position();
            let vel = particle.velocity();
            // Pinned particles have no dynamic mass and are explicit external supports.
            if !particle.is_pinned() {
                mass += m;
                momentum += vel * m;
                angular_momentum += m * pos.perp_dot(vel);
                kinetic += 0.5 * m * vel.length_squared();
            }
            finite &= pos.is_finite() && vel.is_finite();
            positions.push([pos.x, pos.y]);
        }
        particle_count += body.num_particles();
        edge_count += body.edges().len();
        cell_count += body.cells().len();
        pieces.push(json!({"handle": handle.into_raw_parts(), "particles": body.num_particles(),
            "edges": body.edges().len(), "cells": body.cells().len(),
            "topology_version": body.topology_version(), "positions": positions,
            "rest_volume": body.rest_volume(), "volume": body.volume()}));
    }
    json!({"dynamic_particle_mass": mass, "momentum": [momentum.x, momentum.y],
           "angular_momentum_origin": angular_momentum, "kinetic_energy": kinetic,
           "particles": particle_count, "edges": edge_count, "cells": cell_count,
           "soft_bodies": pieces.len(), "finite": finite, "pieces": pieces})
}

fn hash_soft(hash: &mut Sha256, w: &PhysicsWorld) {
    for (handle, body) in w.soft_bodies.iter() {
        let (index, generation) = handle.into_raw_parts();
        hash.update(index.to_le_bytes());
        hash.update(generation.to_le_bytes());
        for particle in body.particles() {
            for value in [particle.position().x, particle.position().y, particle.velocity().x,
                          particle.velocity().y, particle.mass()] {
                hash.update(value.to_bits().to_le_bytes());
            }
        }
    }
}

fn material(p: &Value) -> SoftBodyMaterial {
    let mut material = SoftBodyMaterial::uniform(SpringCoefficients::new(
        real(p, "frequency", 30.0), real(p, "damping_ratio", 1.0)));
    material.deformation_damping = real(p, "deformation_damping", 0.0);
    material.edge_plastic_yield = real(p, "plastic_yield", 0.0);
    material.edge_plastic_creep = real(p, "plastic_creep", 5.0);
    material.edge_plastic_max = real(p, "plastic_max", 0.5);
    material.tear_strain = p.get("tear_strain").and_then(Value::as_f64).map(|v| v as Real);
    material.min_piece = Some(integer(p, "min_piece", 1) as u32);
    material
}

pub fn rope(p: &Value) -> Value {
    let mut w = world(p, Vector::new(0.0, -real(p, "gravity", 9.81)));
    let particles = integer(p, "particles", 25);
    let rope = SoftBodyBuilder::rope(Vector::new(0.0, 3.0), Vector::new(2.0, 3.0), particles)
        .pinned_particles([0]).mass(real(p, "rope_mass", 1.0)).material(material(p))
        .particle_radius(real(p, "particle_radius", 0.02));
    let handle = w.insert_soft_body(rope);
    let last = w.soft_bodies[handle].particle_position(particles - 1);
    let (weight, _) = w.insert(RigidBodyBuilder::dynamic().translation(last + Vector::new(0.0, -0.15)),
                              ColliderBuilder::ball(0.1).mass(real(p, "load_mass", 1.0)));
    w.soft_bodies[handle].attach_particle(particles - 1, weight, &w.bodies);
    let steps = integer(p, "steps", 1200);
    let warmup = integer(p, "warmup", 600);
    let mut times = Timings::default();
    let mut strain = Vec::new();
    let mut attachment_error = Vec::new();
    let mut end_y = Vec::new();
    let mut hash = Sha256::new();
    let mut checkpoints = Vec::new();
    for i in 0..steps {
        times.step(&mut w, i >= warmup);
        hash_soft(&mut hash, &w);
        hash_body(&mut hash, &w.bodies[weight]);
        let body = &w.soft_bodies[handle];
        let maximum_strain = body.edges().iter().filter(|edge| edge.kind == SoftBodyEdgeKind::Structural)
            .map(|edge| ((body.particle_position(edge.vertices[0] as usize) - body.particle_position(edge.vertices[1] as usize)).length() / edge.rest_length - 1.0).abs())
            .fold(0.0_f32, f32::max);
        if i >= warmup {
            strain.push(maximum_strain as f64);
            end_y.push(body.particle_position(particles - 1).y as f64);
            // The attached material point is offset 0.15 along the body's local y-axis.
            let anchor = w.bodies[weight].position() * Vector::new(0.0, 0.15);
            attachment_error.push((body.particle_position(particles - 1) - anchor).length() as f64);
        }
        if i % 120 == 0 { checkpoints.push(json!({"step": i+1, "endpoint": [body.particle_position(particles-1).x, body.particle_position(particles-1).y], "load": body_state(&w.bodies[weight]), "max_strain": maximum_strain})); }
    }
    json!({"timings": times.summary(), "tail_structural_strain": stats(&strain),
        "tail_attachment_error": stats(&attachment_error), "tail_endpoint_y": stats(&end_y),
        "final_soft": soft_state(&w), "final_load": body_state(&w.bodies[weight]),
        "checkpoints": checkpoints, "state_trace_sha256": format!("{:x}", hash.finalize()),
        "effective_threads": w.num_threads()})
}

pub fn stretch(p: &Value) -> Value {
    let mut w = world(p, Vector::ZERO);
    let particles = integer(p, "particles", 11);
    let handle = w.insert_soft_body(SoftBodyBuilder::rope(Vector::ZERO, Vector::X, particles)
        .pinned_particles([0, particles as u32 - 1]).mass(real(p, "mass", 1.0))
        .material(material(p)).particle_radius(real(p, "particle_radius", 0.01)));
    let ramp = integer(p, "ramp_steps", 120);
    let release = integer(p, "release_step", 240);
    let steps = integer(p, "steps", 600);
    let stretch = real(p, "stretch", 0.6);
    let mut times = Timings::default();
    let mut hash = Sha256::new();
    let mut checkpoints = Vec::new();
    let mut first_tear = None;
    for i in 0..steps {
        if first_tear.is_none() {
            if i < release {
                let target = 1.0 + stretch * ((i + 1) as Real / ramp as Real).min(1.0);
                w.soft_bodies[handle].set_particle_kinematic_target(particles - 1, Vector::new(target, 0.0));
            } else if i == release {
                w.soft_bodies[handle].set_particle_pinned(particles - 1, false);
            }
        }
        times.step(&mut w, i >= integer(p, "warmup", 30));
        hash_soft(&mut hash, &w);
        let count = w.soft_bodies.iter().count();
        if count > 1 && first_tear.is_none() { first_tear = Some(i + 1); }
        if i % 30 == 0 || i + 1 == release || i + 1 == steps {
            let state = soft_state(&w);
            let edge_plastic: Vec<_> = w.soft_bodies.iter().flat_map(|(_, b)| b.edges().iter().map(|e| e.plastic_strain())).collect();
            let rest_length: Real = w.soft_bodies.iter().flat_map(|(_, b)| b.edges()).filter(|e| e.kind == SoftBodyEdgeKind::Structural).map(|e| e.rest_length).sum();
            checkpoints.push(json!({"step": i+1, "soft_body_count": count, "structural_rest_length_sum": rest_length,
                "max_plastic_strain": edge_plastic.into_iter().fold(0.0_f32, f32::max),
                "state": state}));
        }
    }
    json!({"timings": times.summary(), "first_tear_step": first_tear,
        "checkpoints": checkpoints, "final_soft": soft_state(&w),
        "state_trace_sha256": format!("{:x}", hash.finalize()), "effective_threads": w.num_threads()})
}

pub fn cut(p: &Value) -> Value {
    let mut w = world(p, Vector::ZERO);
    let handle = w.insert_soft_body(SoftBodyBuilder::grid(Vector::ZERO, Vector::new(1.0, 0.4),
        integer(p, "nx", 9), integer(p, "ny", 5)).mass(real(p, "mass", 2.0))
        .cell_model(SoftBodyCellModel::Corotational).material(material(p)));
    let particles = w.soft_bodies[handle].num_particles();
    for i in 0..particles {
        let pos = w.soft_bodies[handle].particle_position(i);
        w.soft_bodies[handle].set_particle_velocity(i, Vector::new(1.0 - pos.y * 0.5, 2.0 + pos.x * 0.5));
    }
    w.step();
    let before = soft_state(&w);
    let x = real(p, "blade_x", 0.037);
    let started = Instant::now();
    let changed = w.cut_soft_body(handle, &[Vector::new(x, -2.0), Vector::new(x, 2.0)]).is_some();
    let cut_us = started.elapsed().as_secs_f64() * 1.0e6;
    let after = soft_state(&w);
    let mut times = Timings::default();
    for _ in 0..integer(p, "steps", 120) { times.step(&mut w, true); }
    json!({"before_cut": before, "immediately_after_cut": after, "cut_changed_topology": changed,
        "cut_us": cut_us, "after_steps": soft_state(&w), "timings": times.summary(),
        "effective_threads": w.num_threads()})
}

pub fn membrane(p: &Value) -> Value {
    let mut w = world(p, Vector::new(0.0, -real(p, "gravity", 9.81)));
    let nx = integer(p, "nx", 13);
    let ny = integer(p, "ny", 3);
    let mut material = material(p);
    material.young_modulus = real(p, "young_modulus", 2000.0);
    material.poisson_ratio = real(p, "poisson_ratio", 0.3);
    material.elastic_damping_ratio = real(p, "damping_ratio", 1.0);
    let pinned: Vec<_> = (0..ny).chain((nx-1)*ny..nx*ny).map(|i| i as u32).collect();
    let handle = w.insert_soft_body(SoftBodyBuilder::grid(Vector::new(0.0, 1.0), Vector::new(1.0, 0.15), nx, ny)
        .pinned_particles(pinned).mass(real(p, "membrane_mass", 1.0))
        .cell_model(SoftBodyCellModel::Corotational).material(material)
        .particle_radius(real(p, "particle_radius", 0.03)));
    let (ball, _) = w.insert(RigidBodyBuilder::dynamic().translation(Vector::new(0.0, 2.0))
            .ccd_enabled(true), ColliderBuilder::ball(0.15).mass(real(p, "load_mass", 1.0)).restitution(0.0));
    let steps = integer(p, "steps", 1200);
    let mut times = Timings::default();
    let mut hash = Sha256::new();
    let mut samples = Vec::new();
    let mut minimum_ball_y: Real = 2.0;
    let mut minimum_membrane_y: Real = 1.0;
    for i in 0..steps {
        times.step(&mut w, i >= integer(p, "warmup", 600));
        hash_soft(&mut hash, &w);
        hash_body(&mut hash, &w.bodies[ball]);
        minimum_ball_y = minimum_ball_y.min(w.bodies[ball].translation().y);
        minimum_membrane_y = w.soft_bodies[handle].particle_positions().map(|v| v.y).fold(minimum_membrane_y, f32::min);
        if i % 60 == 0 { samples.push(json!({"step": i+1, "ball": body_state(&w.bodies[ball]),
            "center_particle": [w.soft_bodies[handle].particle_position((nx/2)*ny+ny/2).x, w.soft_bodies[handle].particle_position((nx/2)*ny+ny/2).y],
            "volume": w.soft_bodies[handle].volume()})); }
    }
    json!({"timings": times.summary(), "checkpoints": samples, "minimum_ball_y": minimum_ball_y,
        "minimum_membrane_y": minimum_membrane_y, "final_ball": body_state(&w.bodies[ball]),
        "final_soft": soft_state(&w), "state_trace_sha256": format!("{:x}", hash.finalize()),
        "effective_threads": w.num_threads()})
}
