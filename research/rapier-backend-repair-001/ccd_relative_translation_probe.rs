use rapier2d::prelude::*;
use serde_json::{json, Value};
use std::{fs, sync::Mutex};
#[derive(Default)]
struct Events(Mutex<(Real, usize)>);
impl EventHandler for Events {
    fn handle_collision_event(&self, _: &RigidBodySet, _: &ColliderSet, _: CollisionEvent, _: Option<&ContactPair>) {}
    fn handle_contact_force_event(&self, _: Real, _: &RigidBodySet, _: &ColliderSet, pair: &ContactPair, _: Real) {
        let mut state=self.0.lock().unwrap();
        state.0 += pair.solver_manifolds().iter().flat_map(|m| &m.points).map(|p|p.data.impulse).sum::<Real>();
        state.1 += 1;
    }
}
fn run(mode:&str, fraction:Real, target_vx:Real, offset:Real, translation:Real, bullet_target:bool,warmup:bool)->Value {
    let dt=1.0/60.0;
    let av=Vector::new(30000.0,0.0);
    let bv=Vector::new(target_vx,30000.0);
    let ap=Vector::new(-500.0+translation,0.0);
    let bp=Vector::new(ap.x+(av.x-bv.x)*dt*fraction,-bv.y*dt*fraction+offset);
    let mass=if mode=="dynamic_equal" {1.0} else {1_000_000.0};
    let mut world=PhysicsWorld::new();
    world.gravity=Vector::ZERO;
    world.integration_parameters=IntegrationParameters {
        dt, length_unit:100.0, max_ccd_substeps:2, num_solver_iterations:4,
        num_internal_pgs_iterations:1, num_internal_stabilization_iterations:1,
        normalized_allowed_linear_error:0.005, normalized_prediction_distance:0.02,
        normalized_max_corrective_velocity:3.0, normalized_max_linear_velocity:400.0,
        contact_softness:SpringCoefficients{natural_frequency:30.0,damping_ratio:10.0},
        ..Default::default()
    };
    let (a,_)=world.insert(RigidBodyBuilder::dynamic().translation(ap).linvel(av).ccd_enabled(true).can_sleep(false),
        ColliderBuilder::ball(5.0).mass(1.0).friction(0.0).restitution(0.0)
            .active_events(ActiveEvents::CONTACT_FORCE_EVENTS).contact_force_event_threshold(0.0));
    let btype=if mode=="kinematic" {RigidBodyBuilder::kinematic_velocity_based()} else {RigidBodyBuilder::dynamic()};
    let (b,_)=world.insert(btype.translation(bp).linvel(bv).ccd_enabled(bullet_target).can_sleep(false),
        ColliderBuilder::cuboid(2.0,80.0).mass(mass).friction(0.0).restitution(0.0)
            .active_events(ActiveEvents::CONTACT_FORCE_EVENTS).contact_force_event_threshold(0.0));
    if warmup {
        world.bodies[a].set_translation(ap-Vector::X*100000.0,true);
        world.bodies[b].set_translation(bp+Vector::X*100000.0,true);
        world.step();
        world.bodies[a].set_translation(ap,true);
        world.bodies[b].set_translation(bp,true);
        world.bodies[a].set_linvel(av,true);
        world.bodies[b].set_linvel(bv,true);
        world.bodies[a].set_angvel(0.0,true);
        world.bodies[b].set_angvel(0.0,true);
    }
    let events=Events::default();
    let mut trajectory=Vec::new();
    let mut total_impulse=0.0;
    let mut event_count=0;
    let mut max_velocity_change:Real=0.0;
    let mut finite=true;
    let mut max_energy_ratio:Real=0.0;
    let mut max_momentum_error:Real=0.0;
    let mut max_substeps=0;
    let initial_energy=0.5*(av.length_squared()+mass*bv.length_squared());
    for step in 0..8 {
        world.step_with_events(&(),&events);
        let (impulse,count)=std::mem::take(&mut *events.0.lock().unwrap());
        total_impulse+=impulse;
        event_count+=count;
        let ar=&world.bodies[a]; let br=&world.bodies[b];
        let energy=ar.kinetic_energy()+br.kinetic_energy();
        max_momentum_error=max_momentum_error.max(((ar.linvel()-av)+(br.linvel()-bv)*mass).length());
        max_substeps=max_substeps.max(world.physics_pipeline.counters.ccd.num_substeps);
        max_energy_ratio=max_energy_ratio.max(energy/initial_energy);
        max_velocity_change=max_velocity_change.max((ar.linvel()-av).length());
        finite &= ar.translation().is_finite() && ar.linvel().is_finite() && ar.angvel().is_finite()
            && br.translation().is_finite() && br.linvel().is_finite() && br.angvel().is_finite();
        trajectory.push(json!({"step":step,"a_position":[ar.translation().x,ar.translation().y],
            "b_position":[br.translation().x,br.translation().y],"a_velocity":[ar.linvel().x,ar.linvel().y],
            "b_velocity":[br.linvel().x,br.linvel().y],"a_omega":ar.angvel(),"b_omega":br.angvel(),
            "event_impulse":impulse,"events":count,"energy_ratio":energy/initial_energy,
            "ccd_substeps":world.physics_pipeline.counters.ccd.num_substeps}));
    }
    let free=ap+av*(8.0*dt);
    let free_error=(world.bodies[a].translation()-free).length();
    let expect_impact=offset==0.0;
    let physical_ok=finite && max_substeps<=2 && (mode!="dynamic_equal" || max_momentum_error<=0.1) && if expect_impact {total_impulse>1.0 && max_velocity_change>1.0
        && (mode=="kinematic" || max_energy_ratio<=1.0001)}
        else {total_impulse==0.0 && max_velocity_change<=0.02 && free_error<=0.03};
    json!({"id":format!("{mode}-{fraction}-{target_vx}-{offset}-{translation}-{bullet_target}-{warmup}"),
        "mode":mode,"fraction":fraction,"target_vx":target_vx,"offset":offset,"translation":translation,
        "target_bullet":bullet_target,"warmup":warmup,"max_substeps":max_substeps,"max_momentum_error":max_momentum_error,"required":!bullet_target,"expect_impact":expect_impact,
        "finite":finite,"physical_ok":physical_ok,"total_event_impulse":total_impulse,
        "event_count":event_count,"max_velocity_change":max_velocity_change,"free_error":free_error,
        "max_energy_ratio":max_energy_ratio,"trajectory":trajectory})
}
fn main(){
    let args:Vec<_>=std::env::args().collect();assert_eq!(args.len(),2);
    let mut rows=Vec::new();
    for mode in ["dynamic_equal","dynamic_heavy","kinematic"] {
        for fraction in [0.1,0.3,0.5,0.7,0.9] {
            for target_vx in [-15000.0,0.0,15000.0] {
                for offset in [0.0,100.0] {
                    for translation in [0.0,10000.0] {
                        for warmup in [false,true] {
                            rows.push(run(mode,fraction,target_vx,offset,translation,false,warmup));
                        }
                    }
                }
            }
        }
    }
    rows.push(run("dynamic_equal",0.5,0.0,0.0,0.0,true,false));
    rows.push(run("dynamic_equal",0.5,0.0,100.0,0.0,true,false));
    fs::write(&args[1],serde_json::to_vec_pretty(&json!({"schema":"rapier-relative-translational-diagnostic/v2","rows":rows})).unwrap()).unwrap();
}
