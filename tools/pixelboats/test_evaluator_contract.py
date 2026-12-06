"""Adversarial custody tests: evidence, engine completion and sealed extraction."""
import copy
import json
import math
from pathlib import Path
import tempfile
from types import SimpleNamespace
import unittest
from unittest.mock import patch
import zipfile

import qualify
import package


def science_metrics():
    """Synthetic parser fixtures, never represented as actual-engine evidence."""
    metrics = {"force_population":[], "vessel_population":[],"loading_protocol":{
        "version":2,"steps":3600,"seconds":60,"window_steps":240,"threshold_cells":.15,
        "selection":"all 3600 observations in both matched fresh Worlds; no favorable window selection"}}
    for vessel in qualify.MARITIME_HULLS:
        metrics["force_population"].append({"vessel":vessel,"area":100,"maximum_displaced_hull_mass":2,
            "dry_hull_mass":1,"restoring_gradient":-1,"timestep_force_error":0,"timestep_torque_error":0,
            "curves":[{"speed":speed,"drag":speed,"dynamic_lift":0,"froude":0,"wet_area":50,
                "resistance_scale":1,"capacity_scale":1} for speed in (0,12,24,48,72,96)]})
        phase = {"mean_y":90,"mean_angle":0,"mean_vertical_velocity":0,"mean_absolute_spin":0,
            "minimum_dissipation":0,"hull_mass":1,"inertia":100,"position":[100,90],
            "velocity":[0,0],"center_of_mass_local":[0,0]}
        metrics["vessel_population"].append({"vessel":vessel,"rest":dict(phase),
            "loaded":dict(phase,hull_mass=2,inertia=110,mean_y=91),
            "stern_trim":dict(phase,center_of_mass_local=[-1,0]),"bow_trim":dict(phase,center_of_mass_local=[1,0]),
            "recovered":dict(phase),"driven":dict(phase,position=[110,90],velocity=[10,0]),
            "coasting":dict(phase,velocity=[5,0]),
            "paired_trim":[dict(phase,trim=-.6,mean_angle=-.02),dict(phase,trim=.6,mean_angle=.02)]})
    for row in metrics["vessel_population"]:
        for name,ticks in zip(("rest","loaded","stern_trim","bow_trim","recovered","driven","coasting"),(720,480,480,480,360,180,360)):
            row[name].update(ticks=ticks,samples=min(ticks,240))
        for phase in row["paired_trim"]: phase.update(ticks=1200,samples=240)
        row["short_window_loading"]={"difference":1,"threshold":.15,"passed":True,"dry_ticks":720,"loaded_ticks":480,"averaging_ticks":240,"dry_mean_y":90,"loaded_mean_y":91,"disposition":"retained original observation"}
        row["sustained_loading"]=[]
        for ballast in (0,1):
            ids=list(range(10,15));masses=[1+ballast,1,1,1,1]
            arm={k:3600 for k in ("ticks","samples","physics_ticks","water_checks","identity_checks","mass_checks")}
            arm.update(ballast=ballast,seconds=60,water_errors=0,identity_errors=0,mass_errors=0,water_before="100000",water_after="100000",body_ids_before=ids,body_ids_after=ids[:],body_masses_before=masses,body_masses_after=masses[:],mean_y=90+ballast,mean_displaced_assembly_mass=5+ballast,hull_mass=1+ballast,assembly_mass=5+ballast,inertia=100+10*ballast)
            arm["windows"]=[dict(first_tick=i*240,ticks=240,samples=240,mean_y=90+ballast,mean_displaced_assembly_mass=5+ballast) for i in range(15)]
            row["sustained_loading"].append(arm)
        row["sustained_loading_result"]={"vessel":row["vessel"],"difference":1,"threshold":.15,
            "passed":True,"displaced_mass_difference":1,"temporal_window_differences":[
                dict(first_tick=i*240,ticks=240,difference=1,short_window_criterion_passed=True) for i in range(15)]}
    return metrics


def science_log(metrics, checks=667):
    return "PIXELBOATS_MARITIME_SCIENCE_METRICS "+json.dumps(metrics)+f"\nPIXELBOATS_MARITIME_SCIENCE: {checks} checks, 0 failures\n"


def aperture_receipt():
    """Synthetic parser records; actual native logs are retained separately."""
    base={key:0 for key in ("legacy_ingress","valve_ingress","ballast_ingress","breach_ingress", "legacy_discharge","ballast_discharge","bilge_discharge","emergency_discharge","breach_discharge","manifold_transfer","trim_transfer")}
    base.update(version=1,ballast_ingress=21420)
    records=[]
    for solver in ("wave_flow_v1","pressure_flow_v1","pressure_bulk_b2_maritime_v1"):
        for obstruction in ("mask","solid","outside"):
            air=dict(base,breach_discharge=4768);water=dict(air,breach_ingress=3304)
            records.append({"solver":solver,"observed_solver":solver,"obstruction":obstruction,
                "ticks":222,"exact_water":True,"quantity_per_cell":255,"owned_before":21420,"blocked_quantity":21420,
                "air_quantity":16652,"water_quantity":19956,"external_before":5095410,"blocked_external":5095410,
                "external":5096874,"total":5116830,"before_ledger":dict(base),"blocked_ledger":dict(base),
                "air_ledger":air,"water_ledger":water})
    return {"suite":"pixelboats_breach_aperture","passed":True,"completed":True,"checks":18057,"failures":0,
        "source_revision":"a"*40,"native_sha256":"b"*64,"records":records}


def aperture_log(receipt):
    return "PIXELBOATS_BREACH_APERTURE_RESULT "+json.dumps(receipt)+f"\nPIXELBOATS_BREACH_APERTURE: {receipt['checks']} checks, 0 failures\n"


def breach_head_receipt():
    """Synthetic parser controls with an exactly half-full, three-cell-deep tank."""
    records=[];partial=128/255
    heads={"opening_partial":15+partial,"interior_partial":15+partial,"partial_column":16*partial,
           "air_gap":partial,"isolated_partial":partial,"empty_opening":0.,"full_capped":16.}
    for solver in ("wave_flow_v1","pressure_flow_v1","pressure_bulk_b2_maritime_v1"):
        for kind,head in heads.items():
            amounts=[255]*21
            if kind=="opening_partial":amounts[0]=128
            elif kind=="interior_partial":amounts[7]=128
            elif kind=="partial_column":amounts[:16]=[128]*16
            elif kind=="air_gap":amounts[:2]=[128,0]
            elif kind=="isolated_partial":amounts=[128]+[0]*20
            elif kind=="empty_opening":amounts[0]=0
            difference=head-3.;budget=math.copysign(32.*math.sqrt(min(16.,abs(difference))/16.)*255/60.,difference)
            entered=int(max(budget,0));discharged=int(max(-budget,0));after=10710+entered-discharged
            records.append({"solver":solver,"observed_solver":solver,"case":kind,"quantity_per_cell":255,"ticks":121,
                "internal_cells":[0]*42+[255]*42+[0]*84,"column":[{"depth":d,"material":3 if n else 0,"mask":0,"quantity":n,"wet":n/255} for d,n in enumerate(amounts)],
                "external_head":head,"internal_head":3.,"expected_budget":budget,"accounted_budget":budget,
                "entered":entered,"discharged":discharged,"quantity_before":10710,"quantity_after":after,
                "breach_credit_before":0.,"breach_credit_after":budget-entered+discharged,
                "external_after":5000000-after,"total":5000000,"exact_water":True})
    return {"suite":"pixelboats_breach_head","passed":True,"completed":True,"checks":23054,"failures":0,
        "source_revision":"a"*40,"native_sha256":"b"*64,"records":records}


def breach_head_log(receipt):
    return "PIXELBOATS_BREACH_HEAD_RESULT "+json.dumps(receipt)+f"\nPIXELBOATS_BREACH_HEAD: {receipt['checks']} checks, 0 failures\n"


def reef_recovery_receipt():
    """Synthetic parser controls; these identities are never voyage evidence."""
    return {'checks': 26,
     'failures': [],
     'headless': True,
     'native_sha256': 'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb',
     'operation': {'aperture_geometry_clearance': 2.10060501098633,
                   'aperture_local': [23.0, -4.5],
                   'completed': True,
                   'exact_water': True,
                   'extent': [1024, 512],
                   'final_body_ids': [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11],
                   'final_cargo': {'controller': {},
                                   'force_limit': 0.0,
                                   'instance_id': 3,
                                   'linear_velocity': [0.155064851045609, 0.215091302990913],
                                   'mass': 2.59999990463257,
                                   'model': 'reference_barrel',
                                   'position': [416.809936523438, 320.998229980469]},
                   'final_water_quantity': 15035310,
                   'initial_cargo': {'controller': {},
                                     'force_limit': 0.0,
                                     'instance_id': 3,
                                     'linear_velocity': [0.0, 0.0],
                                     'mass': 2.59999990463257,
                                     'model': 'reference_barrel',
                                     'position': [416.0, 329.0]},
                   'initial_casualty': {'attached_mass': 7.06999980658293,
                                        'body_count': 5,
                                        'flood_settings': {'bilge': False,
                                                           'bilge_per_second': 18.0,
                                                           'breach_a': 0.0,
                                                           'breach_a_x': -19.8006076812744,
                                                           'breach_a_y': 3.0,
                                                           'breach_b': 0.45,
                                                           'breach_b_x': 23.0,
                                                           'breach_b_y': -4.5,
                                                           'damage_enabled': True,
                                                           'depth_hold': False,
                                                           'depth_target': 0.0,
                                                           'emergency_blow': False,
                                                           'ingress_per_second': 12.0,
                                                           'tank_fill': -1.0,
                                                           'tank_rate': 24.0,
                                                           'tank_trim': 0.0,
                                                           'valve_mask': 0,
                                                           'version': 2},
                                        'gravity_multiplier': 1.0,
                                        'parameters': {'ballast': 3.0, 'thrust_multiplier': 0.0},
                                        'water_mass': 0.0},
                   'ordinary_f9_controls': True,
                   'original_body_ids': [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11],
                   'original_roster': True,
                   'phases': [{'body': {'controller': {},
                                        'force_limit': 0.0,
                                        'instance_id': 2,
                                        'linear_velocity': [0.200896069407463, 0.312798678874969],
                                        'mass': 6.88000011444092,
                                        'model': 'pixelboat_skiff',
                                        'position': [301.780090332031, 318.566375732422]},
                               'exact_water': True,
                               'label': 'damaged flooding and grounding',
                               'machinery': {'attached_mass': 8.75000011175871,
                                             'body_count': 5,
                                             'flood_settings': {'bilge': False,
                                                                'bilge_per_second': 18.0,
                                                                'breach_a': 0.0,
                                                                'breach_a_x': -19.8006076812744,
                                                                'breach_a_y': 3.0,
                                                                'breach_b': 0.45,
                                                                'breach_b_x': 23.0,
                                                                'breach_b_y': -4.5,
                                                                'damage_enabled': True,
                                                                'depth_hold': False,
                                                                'depth_target': 0.0,
                                                                'emergency_blow': False,
                                                                'ingress_per_second': 12.0,
                                                                'tank_fill': -1.0,
                                                                'tank_rate': 24.0,
                                                                'tank_trim': 0.0,
                                                                'valve_mask': 0,
                                                                'version': 2},
                                             'gravity_multiplier': 1.0,
                                             'parameters': {'ballast': 3.0, 'thrust_multiplier': 0.0},
                                             'water_mass': 1.68},
                               'maximum_water_mass': 1.68,
                               'native_ticks': 1200,
                               'observed_native_completions': 1200,
                               'peak_terrain_contact_impulse': 114.451160430908,
                               'physical_ticks': 1200,
                               'requested_ticks': 1200,
                               'settled_mean_speed': 1.43326955676079,
                               'settled_mean_y': 318.107737528483,
                               'settled_observations': 300,
                               'terrain_contact_frames': 300,
                               'water_quantity': 15035310},
                              {'body': {'controller': {},
                                        'force_limit': 0.0,
                                        'instance_id': 2,
                                        'linear_velocity': [1.02281212806702, -5.09528493881226],
                                        'mass': 5.19999980926514,
                                        'model': 'pixelboat_skiff',
                                        'position': [302.154418945312, 307.092895507812]},
                               'exact_water': True,
                               'label': 'repair, bilge and physical refloating',
                               'machinery': {'attached_mass': 7.06999980658293,
                                             'body_count': 5,
                                             'flood_settings': {'bilge': True,
                                                                'bilge_per_second': 64.0,
                                                                'breach_a': 0.0,
                                                                'breach_a_x': -19.8006076812744,
                                                                'breach_a_y': 3.0,
                                                                'breach_b': 0.0,
                                                                'breach_b_x': 23.0,
                                                                'breach_b_y': -4.5,
                                                                'damage_enabled': True,
                                                                'depth_hold': False,
                                                                'depth_target': 0.0,
                                                                'emergency_blow': False,
                                                                'ingress_per_second': 12.0,
                                                                'tank_fill': -1.0,
                                                                'tank_rate': 24.0,
                                                                'tank_trim': 0.0,
                                                                'valve_mask': 0,
                                                                'version': 2},
                                             'gravity_multiplier': 1.0,
                                             'parameters': {'ballast': 3.0, 'thrust_multiplier': 0.0},
                                             'water_mass': 0.0},
                               'maximum_water_mass': 1.68,
                               'native_ticks': 1201,
                               'observed_native_completions': 1201,
                               'peak_terrain_contact_impulse': 4.07725477218628,
                               'physical_ticks': 1200,
                               'requested_ticks': 1200,
                               'settled_mean_speed': 3.81283291806777,
                               'settled_mean_y': 306.822555338542,
                               'settled_observations': 300,
                               'terrain_contact_frames': 0,
                               'water_quantity': 15035310}],
                   'scene': 'reef_passage',
                   'sea': 297,
                   'water_quantity': 15035310},
     'passed': True,
     'platform': 'Linux',
     'rendered_fps': None,
     'source_revision': 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
     'suite': 'pixelboats_reef_recovery'}


def reef_recovery_log(receipt):
    return "PIXELBOATS_REEF_RECOVERY_RESULT "+json.dumps(receipt)+f"\nPIXELBOATS_REEF_RECOVERY: {receipt['checks']} checks, 0 failures\n"


class QualificationEvidence(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)
        self.path = self.root / "qualification.json"
        voyage = self.root / "wet-voyage.cyboat"
        witness = self.root / "wet-voyage.cyboat.witness"
        voyage.write_bytes(b"synthetic custody fixture; not runtime evidence")
        witness.write_bytes(b"synthetic process expectations")
        shared = {"passed":True,"checks":50,"failures":[],"saved_native_tick":333,
            "saved_physical_tick":332,"saved_extent":[512,512],"voyage_sha256":qualify.sha(voyage),
            "witness_sha256":qualify.sha(witness),"source_revision":"a"*40,"native_sha256":"b"*64}
        created = {**shared,"creation_only":True,"child_mode":False,"fresh_process":False,"pid":11,"process_nonce":"1"*32}
        reopened = {**shared,"creation_only":False,"child_mode":True,"fresh_process":True,
            "pid":22,"parent_pid":11,"process_nonce":"2"*32,"parent_nonce":"1"*32,"native_tick":453,"physical_tick":120}
        principal_voyage = self.root / "principal-voyage.cyboat"
        principal_witness = self.root / "principal-voyage.cyboat.witness"
        principal_voyage.write_bytes(b"synthetic principal custody fixture; not runtime evidence")
        principal_witness.write_bytes(b"synthetic principal process expectations")
        principal_shared = {**shared,"saved_extent":[8192,1024],"principal_world":True,
            "voyage_sha256":qualify.sha(principal_voyage),"witness_sha256":qualify.sha(principal_witness)}
        principal_created = {**created,**principal_shared,"far_edge_paint_acknowledged":True,"pid":33,"process_nonce":"3"*32}
        principal_reopened = {**reopened,**principal_shared,"restored_far_edge_confirmed":True,
            "pid":44,"parent_pid":33,"process_nonce":"4"*32,"parent_nonce":"3"*32}
        cruise_trials = [{"trial":name,"cadence_ticks":cadence,"steps":600,"physical_steps":600,
            "steady_seconds":5.0,"mean_progress_speed":20.0,"steady_progress_speed":20.0,
            "steady_vx_p10":19.0,"steady_vx_p50":20.0,"steady_vx_p90":21.0,
            "steady_mean_propulsor_wetness":0.75,"end":[300.0,96.0]}
            for name,cadence in (("normal_W",1),("principal_pilot_60Hz",1),("principal_pilot_15Hz",4))]
        cruise = {"suite":"pixelboats_cruise","passed":True,"checks":37,"failures":0,"world_width":1024,"world_height":256,
            "semantic_steps":2340,"semantic_delta":1.0/60.0,"settling_steps_per_trial":180,
            "source_revision":"a"*40,"trials":cruise_trials}
        graphical = {"suite":"pixelboats_principal_graphical_display","passed":True,"checks":80,"failures":[],
            "extent":[8192,1024],"headless":False,"source_revision":"a"*40,"physical_ticks":180,"semantic_ticks":179,
            "neutral_input_rearmed":True,"pilot_control_acknowledged":True,"far_edge_paint_acknowledged":True,
            "counts_stable":True,"owners_retired":True,"offscreen_native_ticks":11,"offscreen_physical_ticks":12,
            "distinct_view_hashes":10,"views":[{"native_probe_confirmed":True,"probe_in_view":True,"screenshot_sha256":format(i,"064x")} for i in range(10)]}
        principal = {"passed":True,"checks":100,"failures":[],"extent":[8192,1024],"semantic_ticks":4000,
            "physical_ticks":4000,"furthest_x":7984,"far_edge_paint_acknowledged":True,"headless":True,
            "neutral_input_rearmed":True,"pilot_control_acknowledged":True,"source_revision":"a"*40}
        graphical["performance"] = {"pending_compact_enabled":False,"play_native_ticks":180,"play_physical_ticks":180, **{clock:{"count":180,
            "mean":25.0,"p50":24.0,"p95":28.0,"p99":29.0,"maximum":30.0}
            for clock in ("frame_wall_ms","native_step_ms","coupled_step_ms","upload_ms")}}
        graphical["publication_trace"] = [{"rectangles":128,"bytes":4096,"render_serial":i+2,
            "acknowledged_serial":i+1} for i in range(6)]
        compact_graphical = copy.deepcopy(graphical)
        compact_graphical["performance"]["pending_compact_enabled"] = True
        marine_voyage = {"suite":"pixelboats_marine_voyage","passed":True,"completed":True,
            "fresh_process":True,"checks":39,"failures":[],"child_mode":False,"creation_only":False,
            "process_nonce":"5"*32,"source_revision":"a"*40,"native_sha256":"b"*64}
        marine_voyage["child"] = {**marine_voyage,"checks":57.0,"child_mode":True,"process_nonce":"6"*32,
            "comparison":{"exact_world_bytes":True,"exact_world_hash":True,"exact_internal_cells":True,
                          "exact_internal_quantity":True,"continued_target_distance":2.0,"continued_peak_load":15.0}}
        pressure_voyage={"suite":"pixelboats_pressure_voyage","passed":True,"completed":True,"checks":202,
            "failures":[],"source_revision":"a"*40,"native_sha256":"b"*64,"profiles":[]}
        for index,solver in enumerate(("pressure","pressure_bulk")):
            profile={**marine_voyage,"suite":"pixelboats_pressure_voyage_profile","solver":solver,
                     "checks":40.0,"process_nonce":f"{index*2+7:x}"*32}
            profile["child"]={**marine_voyage["child"],"suite":"pixelboats_pressure_voyage_profile","solver":solver,
                "checks":60.0,"process_nonce":f"{index*2+8:x}"*32,
                "comparison":{**marine_voyage["child"]["comparison"],"exact_host_masks":True,
                              "exact_water_options":True,"conserved_continuation":True}}
            pressure_voyage["profiles"].append(profile)
        lab_campaign={"suite":"pixelboats_lab_campaign","passed":True,"checks":192,"failures":[],
            "owners_retired":True,"source_revision":"a"*40,"native_sha256":"b"*64,"experiments":[]}
        for index,(identity,duration) in enumerate(qualify.LAB_SCHEDULES):
            lab_campaign["experiments"].append({"id":identity,"duration":duration,
                "model":"pixelboat_flood_test" if index in (8,9) else "pixelboat_motor",
                "completed":True,"consecutive_history":True,"retained_water_ledger":True,"exact_water":True,"original_body":True,
                "physical_ticks":duration,"native_ticks":duration-1,"observations":duration,"history":min(duration,900),
                "initial_quantity":18500760,"final_quantity":18500760,"minimum_weight":.2,"maximum_weight":2.5,
                "minimum_y":280.,"maximum_y":360.,"final_y":300.,"maximum_water_mass":3.36,"final_water_mass":0.,
                "peak_anchor_load":100.,"peak_drogue_load":50.,"peak_throttle":1.,"minimum_payloads":0})
        harbour_rescue={"suite":"pixelboats_harbour_rescue","passed":True,"checks":27,"failures":[],
            "source_revision":"a"*40,"native_sha256":"b"*64,"headless":True,"rendered_fps":None,"operation":{
                "completed":True,"driver_active":True,"original_roster":True,"exact_water":True,
                "unpowered_casualty":True,"damaged_casualty":True,"body_count":11,"water_quantity":25348530,
                "original_body_ids":list(range(1,12)),"final_body_ids":list(range(1,12)),
                "original_casualty_body":6,"final_casualty_body":6,"casualty_instance":2,"casualty_model":"pixelboat_survey",
                "final_water_quantity":25348530,"water_before":.26,"pump_start_water":.23,"final_water_mass":0.,
                "peak_load":1300.,"source_y_min":291.,"source_y_max":312.,"casualty_y_min":290.,"casualty_y_max":310.,
                "sea":297.,"coupled_steps_per_second":32.,"native_ticks":2425,"physical_ticks":2426,"tow_ticks":775,
                "sampled_native_completions":2421,"changed_faces":2096423,"casualty_before":[380.,299.],
                "harbour_arrival":[189.,301.],"final_position":[204.,298.],
                "attached_line":{"state":"attached","target_instance":2},"final_line":{"state":"released","target_instance":2},
                "final_tug":{"instance_id":1,"model":"pixelboat_tug","position":[152.,299.],"linear_velocity":[2.6,6.5]},
                "final_casualty":{"instance_id":2,"model":"pixelboat_survey","position":[203.,299.],"linear_velocity":[-3.5,6.6]},
                "native_step_ms":{"p50":9.6,"p95":17.7,"p99":25.},"coupled_step_ms":{"p50":29.,"p95":42.,"p99":128.},
                "measured_phases":[{"requested":n,"physical_ticks":n,"native_ticks":n-1} for n in (45,30,1200,3)]}}
        trench_metrics={"pixelboat_tug":{"ballast":3.5778,"trim":-.533,"start":[133.,157.6],"finish":[449.,151.76],
            "minimum_y":151.38,"maximum_y":157.6,"maximum_pitch":.441,"minimum_immersion":.957,"maximum_speed":17.,
            "largest_pump_budget":246,"deep":{"mean":158.6,"minimum":157.6,"maximum":159.7,"max_speed":.61,
                "state":{"water_mass":1.85,"gravity_multiplier":1.,"attitude":.1}},
            "ascent":{"mean":112.7,"minimum":111.9,"maximum":114.,"max_speed":1.92,
                "state":{"water_mass":1.85,"gravity_multiplier":1.}},
            "recovered":{"mean":102.8,"minimum":92.5,"maximum":110.,"max_speed":19.2,
                "state":{"water_mass":0.,"gravity_multiplier":1.}},
            "samples":[{"tick":tick,"position":[133.+tick*.26,155.],"velocity":[15.,0.],"attitude":.1,"water_mass":1.85} for tick in range(0,1200,120)]}}
        trench_workbench={"suite":"pixelboats_trench_workbench","passed":True,"checks":34,"failures":[],
            "source_revision":"a"*40,"native_sha256":"b"*64,"headless":True,"voyage":{
                "scene":"coastal_trench","extent":[1024,512],"sea":297,"body_count":7,"original_roster":True,"completed":True,
                "exact_water":True,"ordinary_f9_controls":True,
                "initial_parameters":{"ballast":3.5778003,"trim":-.5331677,"shaft_power":420.},
                "loading_receipts":[{"target":target,"unchanged":True,
                    "before":{"ballast":3.5778003,"trim":-.5331677,"shaft_power":420.},
                    "after":{"ballast":3.5778003,"trim":-.5331677,"shaft_power":420.}} for target in (345,317)],
                "water_quantity":41633340,"final_water_quantity":41633340,"original_body_ids":list(range(1,8)),"final_body_ids":list(range(1,8)),
                "travel":{"start":[153.8,347.3],"finish":[313.5,342.5],"horizontal_cells":159.7},"phases":[]}}
        for label,duration,mean,low,high,immersion,water in (
                ("descent and depth hold",1800,348.4,300.,355.,.69,1.83),
                ("continuous submerged propulsion",1200,341.8,341.,348.,.98,2.17),
                ("controlled ascent",1800,319.6,315.,342.,.82,1.72),
                ("emergency surface recovery",900,311.9,300.,320.,.21,0.)):
            trench_workbench["voyage"]["phases"].append({"label":label,"requested_ticks":duration,"physical_ticks":duration,
                "native_ticks":duration,"exact_water":True,"final_water_quantity":41633340,"observed_native_completions":duration,
                "minimum_y":low,"maximum_y":high,"mean_y":mean,
                "minimum_immersion":immersion,"maximum_pitch":.4,"body":{"instance_id":1,"model":"pixelboat_tug","position":[313.,mean]},
                "machinery":{"gravity_multiplier":1.,"water_mass":water}})
        voyage_dialog={"suite":"pixelboats_voyage_dialog","passed":True,"completed":True,"checks":41,"failures":[],
            "source_revision":"a"*40,"native_sha256":"b"*64,"platform":"Linux","headless":True,"fresh_process":False,
            "dialog":{"project":"/temporary/project/godot/","legacy_unconfigured_directory":"/temporary/project/godot",
                "documents":"","user_data":"/persistent/profile","initial_directory":"/persistent/profile","uses_documents":False,
                "selected_file":"/persistent/profile/pixelboats/dialog-"+"c"*32+"/my retained voyage.cyboat",
                "saved_sha256":"d"*64,"saved_native_tick":0,"restored":True,"dialogs":[]}}
        for label,saving,directory in (("fresh Save voyage",True,"/persistent/profile"),("fresh Open voyage",False,"/persistent/profile"),
                ("Save after user navigation",True,"/persistent/profile/pixelboats/dialog-"+"c"*32),
                ("Open in a new application owner",False,"/persistent/profile")):
            voyage_dialog["dialog"]["dialogs"].append({"label":label,"saving":saving,"directory":directory,
                "current_path":directory+("/pixelboats-voyage.cyboat" if saving else "/")})
        text = {
            "test_pixelboats_legacy_import": "PIXELBOATS_LEGACY_IMPORT PASS checks=34 actual_physics_ticks=12 source_commit=99a28299703b94bb4403b27c2cfcd88852e134f1\n",
            "test_pixelboats_cruise": "PIXELBOATS_CRUISE_RESULT "+json.dumps(cruise)+"\n",
            "test_pixelboats_actor_canvas": "PIXELBOATS_ACTOR_CANVAS PASS checks=225 actual_physics_ticks=384 ordinary_canvas_presets=7 principal_vessel_types=9\n",
            "test_pixelboats_hydro_geometry": "PIXELBOATS_HYDRO_GEOMETRY: 50 checks, 0 failures\n",
            "test_pixelboats_rectangle_sweep": "PIXELBOATS_RECTANGLES PASS checks=1000\n",
            "test_pixelboats_large_world_native": "PIXELBOATS_LARGE_WORLD_NATIVE PASS checks=2000 canvases=7 warmup_per_canvas=64 measured_per_canvas=128 no_gpu_fps_claim=true\n",
            "test_pixelboats_flooding_workbench": 'PIXELBOATS_FLOODING_WORKBENCH_RESULT {"passed":true,"checks":50,"failures":[]}\n',
            "test_pixelboats_voyage_create": "PIXELBOATS_VOYAGE_RESULT "+json.dumps(created)+"\n",
            "test_pixelboats_voyage": "PIXELBOATS_VOYAGE_RESULT "+json.dumps(reopened)+"\n",
            "test_pixelboats_voyage_principal_create": "PIXELBOATS_VOYAGE_RESULT "+json.dumps(principal_created)+"\n",
            "test_pixelboats_voyage_principal": "PIXELBOATS_VOYAGE_RESULT "+json.dumps(principal_reopened)+"\n",
            "test_pixelboats_canvas_contract": "PIXELBOATS_CANVAS PASS assertions=47\n",
            "test_pixelboats_checkpoint": "PIXELBOATS_CHECKPOINT PASS checks=200 captured_tick=96 resumed_ticks=96 bytes=1000 exact_native_state=true driver_phase_retained=true paused_body_publications=33 body_counterexamples=3 resumed_material_interaction=true\n",
            "test_pixelboats_renaissance_contracts": "{\"suite\":\"pixelboats_renaissance_contracts\",\"checks\":100,\"failures\":0}\n",
            "test_pixelboats_flooding": "{\"suite\":\"pixelboats_flooding\",\"checks\":100,\"failures\":0,\"semantic_ticks\":1200}\n",
            "test_pixelboats_renaissance_mechanics": "PIXELBOATS_RENAISSANCE_MECHANICS: 100 checks, 0 failures, 1800 semantic steps\n",
            "test_pixelboats_large_world_display": "PIXELBOATS_LARGE_WORLD_DISPLAY_RESULT "+json.dumps(graphical)+"\n",
            "test_pixelboats_large_world_display_compact": "PIXELBOATS_LARGE_WORLD_DISPLAY_RESULT "+json.dumps(compact_graphical)+"\n",
            "test_pixelboats_render_pending": "PIXELBOATS_RENDER_PENDING: 65 checks, 0 failures\n",
            "test_pixelboats_large_world": "PIXELBOATS_LARGE_WORLD_RESULT "+json.dumps(principal)+"\n",
            "import": "Godot engine import complete\n",
            "test_pixelboats_worker": "PIXELBOATS_WORKER: 23 checks, 0 failures\n",
            "test_pixelboats_water_driver": "PIXELBOATS_WATER_DRIVER: PASS (269 checks, 0 failures)\n",
            "test_pixelboats_hydromechanics": "PIXELBOATS_HYDROMECHANICS: 81 checks, 0 failures\n",
            "test_pixelboats_maritime_hydrodynamics": "PIXELBOATS_MARITIME_HYDRODYNAMICS: 791 checks, 0 failures\n",
            "test_pixelboats_maritime_science": science_log(science_metrics()),
            "test_pixelboats_maritime_equipment": "PIXELBOATS_MARITIME_EQUIPMENT_RESULT "+json.dumps({
                "suite":"pixelboats_maritime_equipment","passed":True,"checks":33,"failures":[],
                "source_revision":"a"*40,"native_sha256":"b"*64,"operation":{
                    "completed":True,"body_count":12,"cargo_instance":3,"cargo_mass":2.6,
                    "winch_work":11000.,"peak_load":500.,"cargo_displacement":(420**2+50**2)**.5,
                    "submerged":[420.,390.],"lifted":[415.,312.],"delivered":[840.,340.],
                    "native_ticks":2739,"physical_ticks":2739,"final_line":{"state":"released"}}})+"\n",
            "test_pixelboats_pose_publication": "PIXELBOATS_POSE_PUBLICATION: 3800 checks, 0 failures\n",
            "test_pixelboats_hydro_cavities": "PIXELBOATS_HYDRO_CAVITIES: 565 checks, 0 failures\n",
            "test_pixelboats_pressure_checkpoint": "PIXELBOATS_PRESSURE_CHECKPOINT: 663 checks, 0 failures\n",
            "test_pixelboats_pressure_voyage": "PIXELBOATS_PRESSURE_VOYAGE_RESULT "+json.dumps(pressure_voyage)+"\n",
            "test_pixelboats_lab_campaign": "PIXELBOATS_LAB_CAMPAIGN_RESULT "+json.dumps(lab_campaign)+"\n",
            "test_pixelboats_harbour_rescue": "PIXELBOATS_HARBOUR_RESCUE_RESULT "+json.dumps(harbour_rescue)+"\n",
            "test_pixelboats_towing": "PIXELBOATS_TOWING: 44 checks, 0 failures\n",
            "test_pixelboats_marine_voyage": "PIXELBOATS_MARINE_VOYAGE_RESULT "+json.dumps(marine_voyage)+"\n",
            "test_pixelboats_maritime_workbench": "PIXELBOATS_MARITIME_WORKBENCH_RESULT "+json.dumps({
                "suite":"pixelboats_maritime_workbench","passed":True,"completed":True,"checks":63,"failures":[],
                "source_revision":"a"*40,"native_sha256":"b"*64,"operations":[
                    {"route":route,"body_count":count,"peak_load":15.0,"target_before":[200.0,300.0],"target_after":[180.0,300.0]}
                    for route,count in (("cargo_route",12),("archipelago",11))]})+"\n",
            "test_pixelboats_marine_operations": "PIXELBOATS_MARINE_OPERATIONS: 8767 checks, 0 failures\n",
            "test_pixelboats_voyage_dialog": "PIXELBOATS_VOYAGE_DIALOG_RESULT "+json.dumps(voyage_dialog)+"\nPIXELBOATS_VOYAGE_DIALOG: 41 checks, 0 failures\n",
            "test_pixelboats_trench_workbench": "PIXELBOATS_TRENCH_WORKBENCH_RESULT "+json.dumps(trench_workbench)+"\n",
            "test_pixelboats_trench_navigation": "PIXELBOATS_SUBMERGED_NAVIGATION: 6506 checks, 0 failures\nPIXELBOATS_SUBMERGED_NAVIGATION_METRICS "+json.dumps(trench_metrics)+"\n",
            "test_pixelboats_submerged_navigation": "PIXELBOATS_SUBMERGED_NAVIGATION: 6506 checks, 0 failures\nPIXELBOATS_SUBMERGED_NAVIGATION_METRICS "+json.dumps({"pixelboat_survey":trench_metrics["pixelboat_tug"]})+"\n",
            "test_pixelboats_marine_flooding": "PIXELBOATS_MARINE_FLOODING: 24896 checks, 0 failures\n",
            "test_pixelboats_breach_aperture": aperture_log(aperture_receipt()),
            "test_pixelboats_breach_head": breach_head_log(breach_head_receipt()),
            "test_pixelboats_reef_recovery": reef_recovery_log(reef_recovery_receipt()),
            "test_pixelboats_pressure_bulk_flooding": "PIXELBOATS_PRESSURE_BULK_FLOODING: 12451 checks, 0 failures\n",
            "test_pixelboats_pressure_bulk_mechanics": "PIXELBOATS_PRESSURE_BULK_MECHANICS: 481 checks, 0 failures\n",
            "test_pixelboats_pressure_workbench": "PIXELBOATS_PRESSURE_WORKBENCH_RESULT "+json.dumps({
                "suite":"pixelboats_pressure_workbench","passed":True,"completed":True,"checks":1834,"failures":[],
                "source_revision":"a"*40,"native_sha256":"b"*64,"headless":True,
                "profiles":[{"solver":solver,"extent":[8192,1024],"body_count":11,"completed":True,"camera_far":True,
                    "physical_ticks":180,"native_ticks":179,"initial_water_cells":815130,"water_quantity":208066740,
                    "rendered_fps":None,"start":[170.,580.],"finish":[230.,580.],
                    "native_step_ms":{"p50":10.,"p95":15.,"p99":20.},"coupled_step_ms":{"p50":20.,"p95":25.,"p99":30.},
                    "publication":[{"rectangles":12,"bytes":1000,"render_serial":i+2,"acknowledged_serial":i+1} for i in range(6)]}
                    for solver in ("pressure","pressure_bulk")]})+"\n",
            "test_pixelboats_voyage_migration": "PIXELBOATS_VOYAGE_MIGRATION_RESULT "+json.dumps({
                "suite":"pixelboats_voyage_migration","passed":True,"checks":58,"failures":[],
                "legacy_file_sha256":"cefb35d809926460c9e4c5a518e4160d842e13a96cd98e6cdc771174f585632e",
                "external_bytes_equal":True,"compartments_equal":True,"continued":True,
                "source_revision":"a"*40,"native_sha256":"b"*64})+"\n",
            "test_pixelboats_workbench": 'PIXELBOATS_WORKBENCH_RESULT {"checks":128,"failures":[],"passed":true,"headless":false}\n',
        }
        self.report = {"schema":"cybersand-pixelboats-qualification-v1", "status":"passed",
            "development":False,"completed":True,"results":[],"source_commit":"a"*40,"native_sha256":"b"*64,
            "voyage_artifacts":{"voyage":{"path":voyage.name,"sha256":qualify.sha(voyage)},
                                "witness":{"path":witness.name,"sha256":qualify.sha(witness)}}}
        self.report["principal_voyage_artifacts"] = {
            "voyage":{"path":principal_voyage.name,"sha256":qualify.sha(principal_voyage)},
            "witness":{"path":principal_witness.name,"sha256":qualify.sha(principal_witness)}}
        for name, output in text.items():
            log = self.root / (name + ".log")
            log.write_text(output)
            self.report["results"].append({"name":name,"status":"passed","returncode":0,
                "natural_completion":True,"log":log.name,"log_sha256":qualify.sha(log),
                "completion":qualify.completion(name,output),"requires_display":name.endswith("workbench") or name in qualify.DISPLAY_CASES,
                "command":["pinned-godot", "--path", "source-matched-project"]})
        self.save()

    def save(self):
        qualify.write(self.path,self.report)

    def refused(self):
        self.save()
        with self.assertRaises(ValueError):
            qualify.verify_report(self.path,require_graphical=True)

    def test_complete_original_logs_are_required(self):
        self.assertEqual(qualify.verify_report(self.path,require_graphical=True),self.report)

    def test_maritime_populations_and_unique_success_are_required(self):
        for name, marker, minimum in (
            ("test_pixelboats_maritime_hydrodynamics", "PIXELBOATS_MARITIME_HYDRODYNAMICS", 791),
            ("test_pixelboats_pose_publication", "PIXELBOATS_POSE_PUBLICATION", 3800),
            ("test_pixelboats_hydro_cavities", "PIXELBOATS_HYDRO_CAVITIES", 565),
            ("test_pixelboats_pressure_checkpoint", "PIXELBOATS_PRESSURE_CHECKPOINT", 663),
            ("test_pixelboats_towing", "PIXELBOATS_TOWING", 44),
            ("test_pixelboats_render_pending", "PIXELBOATS_RENDER_PENDING", 65),
            ("test_pixelboats_marine_operations", "PIXELBOATS_MARINE_OPERATIONS", 8767),
            ("test_pixelboats_marine_flooding", "PIXELBOATS_MARINE_FLOODING", 24896),
            ("test_pixelboats_pressure_bulk_flooding", "PIXELBOATS_PRESSURE_BULK_FLOODING", 12451),
            ("test_pixelboats_pressure_bulk_mechanics", "PIXELBOATS_PRESSURE_BULK_MECHANICS", 481),
        ):
            footer = f"{marker}: {minimum} checks, 0 failures\n"
            self.assertEqual(qualify.completion(name, footer)["checks"], minimum)
            for bad in (footer.replace(str(minimum), str(minimum-1)),
                        footer.replace("0 failures", "1 failures"), footer+footer):
                with self.subTest(name=name,footer=bad), self.assertRaises(ValueError):
                    qualify.completion(name,bad)

    def test_migration_requires_actual_cp05_bytes_and_continuation(self):
        base = next(row["completion"] for row in self.report["results"] if row["name"] == "test_pixelboats_voyage_migration")
        for key,value in (("checks",57),("passed",False),("failures",["bad"]),
                          ("legacy_file_sha256","0"*64),("external_bytes_equal",False),
                          ("compartments_equal",False),("continued",False)):
            receipt = {**base,key:value}
            with self.subTest(field=key),self.assertRaises(ValueError):
                qualify.completion("test_pixelboats_voyage_migration","PIXELBOATS_VOYAGE_MIGRATION_RESULT "+json.dumps(receipt)+"\n")

    def test_science_requires_all_hulls_force_curves_and_actual_load_response(self):
        base = science_metrics()
        changes = [("force_population",base["force_population"][:-1]),
            ("force_population",0,"vessel","pixelboat_skiff"),
            ("force_population",0,"restoring_gradient",0),
            ("force_population",0,"timestep_force_error",.002),
            ("force_population",0,"curves",[]),
            ("vessel_population",0,"loaded","hull_mass",1),
            ("vessel_population",0,"driven","position",[100,90]),
            ("vessel_population",0,"coasting","velocity",[10,0]),
            ("vessel_population",0,"paired_trim",1,"mean_angle",-.02)]
        for change in changes:
            metrics = copy.deepcopy(base)
            target = metrics
            for key in change[:-2]: target = target[key]
            target[change[-2]] = change[-1]
            with self.subTest(change=change),self.assertRaises(ValueError):
                qualify.completion("test_pixelboats_maritime_science",science_log(metrics))
        for text in (science_log(base,666),science_log(base)*2,
                     science_log(base).replace("0 failures","1 failures")):
            with self.assertRaises(ValueError):
                qualify.completion("test_pixelboats_maritime_science",text)

    def test_sustained_science_requires_complete_windows_and_actual_custody(self):
        changes=[("sustained_loading",[]),("rest","ticks",719),
            ("sustained_loading_result","difference",0),("sustained_loading_result","passed",False),
            ("sustained_loading_result","temporal_window_differences",[]),
            ("sustained_loading_result","temporal_window_differences",0,"short_window_criterion_passed",False),
            ("short_window_loading","passed",False),("short_window_loading","difference",0),
            ("sustained_loading",0,"ticks",3599),("sustained_loading",0,"water_checks",3599),
            ("sustained_loading",0,"water_after","99999"),("sustained_loading",0,"identity_errors",1),
            ("sustained_loading",0,"body_ids_after",[1,2,3,4,5]),("sustained_loading",0,"mass_errors",1),
            ("sustained_loading",0,"assembly_mass",99),("sustained_loading",0,"windows",[]),
            ("sustained_loading",0,"windows",0,"first_tick",1),
            ("sustained_loading",0,"windows",0,"mean_y",float("nan")),("sustained_loading",1,"mean_y",90.15)]
        for change in changes:
            metrics=science_metrics();target=metrics["vessel_population"][0]
            for key in change[:-2]: target=target[key]
            target[change[-2]]=change[-1]
            with self.subTest(change=change),self.assertRaises(ValueError):
                qualify.completion("test_pixelboats_maritime_science",science_log(metrics))

    def test_sustained_science_preserves_the_fixed_depth_and_exposure_thresholds(self):
        metrics=science_metrics();row=metrics["vessel_population"][0]
        row["sustained_loading"][1]["mean_y"]=90.15
        for window in row["sustained_loading"][1]["windows"]: window["mean_y"]=90.15
        row["sustained_loading_result"]["difference"]=.15
        with self.assertRaises(ValueError):
            qualify.completion("test_pixelboats_maritime_science",science_log(metrics))
        for key,value in (("steps",3599),("window_steps",239),("threshold_cells",.14),("selection","favorable windows")):
            metrics=science_metrics();metrics["loading_protocol"][key]=value
            with self.subTest(field=key),self.assertRaises(ValueError):
                qualify.completion("test_pixelboats_maritime_science",science_log(metrics))

    def test_science_retains_truthful_adverse_short_windows(self):
        metrics=science_metrics();row=metrics["vessel_population"][0]
        row["loaded"]["mean_y"]=89.5
        row["short_window_loading"].update(difference=-.5,passed=False,loaded_mean_y=89.5)
        accepted=qualify.completion("test_pixelboats_maritime_science",science_log(metrics))
        self.assertIs(accepted["metrics"]["vessel_population"][0]["short_window_loading"]["passed"],False)
        row["short_window_loading"]["passed"]=True
        with self.assertRaises(ValueError):
            qualify.completion("test_pixelboats_maritime_science",science_log(metrics))

    def test_marine_voyage_requires_two_exact_continued_lifetimes(self):
        base = next(row["completion"] for row in self.report["results"] if row["name"] == "test_pixelboats_marine_voyage")
        changes = [("checks", 36), ("completed", False), ("child", "checks", 55),
            ("child", "checks", 55.5), ("child", "checks", float("nan")),
            ("child", "checks", float("inf")), ("child", "checks", True), ("child", "checks", "55"),
            ("child", "process_nonce", base["process_nonce"]), ("child", "native_sha256", "c"*64),
            ("child", "comparison", "exact_internal_cells", False),
            ("child", "comparison", "continued_target_distance", .5),
            ("child", "comparison", "continued_peak_load", float("nan"))]
        for change in changes:
            receipt = copy.deepcopy(base)
            target = receipt
            for key in change[:-2]: target = target[key]
            target[change[-2]] = change[-1]
            with self.subTest(change=change), self.assertRaises(ValueError):
                qualify.completion("test_pixelboats_marine_voyage", "PIXELBOATS_MARINE_VOYAGE_RESULT "+json.dumps(receipt)+"\n")

    def test_pressure_consumers_require_complete_distinct_native_laws(self):
        base = next(row["completion"] for row in self.report["results"] if row["name"] == "test_pixelboats_pressure_workbench")
        for field,value in (("solver","wave"),("extent",[512,512]),("body_count",5),
                            ("physical_ticks",179),("native_ticks",178),("camera_far",False),
                            ("finish",[170.,580.]),("rendered_fps",60.),("water_quantity",1),
                            ("publication",[]),("native_step_ms",{"p50":10,"p95":5,"p99":20})):
            receipt = copy.deepcopy(base)
            receipt["profiles"][0][field] = value
            with self.subTest(field=field),self.assertRaises(ValueError):
                qualify.completion("test_pixelboats_pressure_workbench", "PIXELBOATS_PRESSURE_WORKBENCH_RESULT "+json.dumps(receipt)+"\n")

    def test_pressure_voyages_require_four_exact_lifetimes_and_real_custody(self):
        base=next(row["completion"] for row in self.report["results"] if row["name"]=="test_pixelboats_pressure_voyage")
        for change in (("checks",201),("profiles",0,"solver","wave"),("profiles",0,"checks",39.0),
                       ("profiles",1,"child","checks",59.999),("profiles",1,"child","checks",60.5),
                       ("profiles",1,"child","checks",float("nan")),
                       ("profiles",1,"child","process_nonce",base["profiles"][0]["child"]["process_nonce"]),
                       ("profiles",1,"child","comparison","exact_host_masks",False),
                       ("profiles",0,"child","comparison","conserved_continuation",False),
                       ("profiles",0,"child","comparison","continued_target_distance",.5),
                       ("profiles",1,"child","native_sha256","c"*64)):
            receipt=copy.deepcopy(base)
            target=receipt
            for key in change[:-2]: target=target[key]
            target[change[-2]]=change[-1]
            with self.subTest(change=change),self.assertRaises(ValueError):
                qualify.completion("test_pixelboats_pressure_voyage","PIXELBOATS_PRESSURE_VOYAGE_RESULT "+json.dumps(receipt)+"\n")

    def test_harbour_rescue_requires_full_recovery_custody_and_original_physical_casualty(self):
        base=next(row["completion"] for row in self.report["results"] if row["name"]=="test_pixelboats_harbour_rescue")
        for change in (("checks",26),("rendered_fps",60.),("operation","completed",False),
                       ("operation","original_roster",False),("operation","exact_water",False),
                       ("operation","final_body_ids",list(range(2,13))),("operation","final_casualty_body",7),
                       ("operation","original_body_ids",[1]*11),("operation","casualty_instance",3),
                       ("operation","unpowered_casualty",False),("operation","damaged_casualty",False),
                       ("operation","driver_active",False),("operation","changed_faces",0),
                       ("operation","final_water_quantity",25348531),("operation","physical_ticks",1277),
                       ("operation","measured_phases",2,"physical_ticks",1199),
                       ("operation","measured_phases",2,"native_ticks",1198),
                       ("operation","measured_phases",2,"requested",1199),
                       ("operation","harbour_arrival",[270.,301.]),("operation","final_position",[240.,298.]),
                       ("operation","water_before",.1),("operation","final_water_mass",.01),
                       ("operation","peak_load",1.),("operation","source_y_max",291.2),
                       ("operation","final_casualty","instance_id",3),
                       ("operation","final_line","state","attached"),
                       ("operation","native_step_ms","p95",float("nan")),
                       ("operation","coupled_step_ms","p95",10.)):
            receipt=copy.deepcopy(base)
            target=receipt
            for key in change[:-2]: target=target[key]
            target[change[-2]]=change[-1]
            with self.subTest(change=change),self.assertRaises(ValueError):
                qualify.completion("test_pixelboats_harbour_rescue","PIXELBOATS_HARBOUR_RESCUE_RESULT "+json.dumps(receipt)+"\n")

    def test_tug_submerged_population_requires_actual_continuous_navigation_and_tank_recovery(self):
        base=next(row["completion"]["metrics"] for row in self.report["results"] if row["name"]=="test_pixelboats_trench_navigation")
        for change in (("finish",[253.,151.]),("minimum_immersion",.9),("maximum_pitch",.65),
                       ("minimum_y",128.),("maximum_y",180.),("deep","mean",163.),
                       ("ascent","mean",128.),("recovered","mean",115.),
                       ("recovered","state","water_mass",.01),("deep","state","gravity_multiplier",.5),
                       ("samples",[]),("maximum_speed",float("nan"))):
            receipt=copy.deepcopy(base)
            target=receipt["pixelboat_tug"]
            for key in change[:-2]: target=target[key]
            target[change[-2]]=change[-1]
            with self.subTest(change=change),self.assertRaises(ValueError):
                qualify.completion("test_pixelboats_trench_navigation","PIXELBOATS_SUBMERGED_NAVIGATION: 6506 checks, 0 failures\nPIXELBOATS_SUBMERGED_NAVIGATION_METRICS "+json.dumps(receipt)+"\n")
        for count,receipt in ((6505,base),(6506,{"pixelboat_survey":base["pixelboat_tug"]})):
            with self.subTest(count=count,keys=list(receipt)),self.assertRaises(ValueError):
                qualify.completion("test_pixelboats_trench_navigation",f"PIXELBOATS_SUBMERGED_NAVIGATION: {count} checks, 0 failures\nPIXELBOATS_SUBMERGED_NAVIGATION_METRICS "+json.dumps(receipt)+"\n")

    def test_survey_submerged_population_is_independently_complete(self):
        base=next(row["completion"]["metrics"] for row in self.report["results"] if row["name"]=="test_pixelboats_submerged_navigation")
        for count,receipt in ((6505,base),(6506,{"pixelboat_tug":base["pixelboat_survey"]})):
            with self.subTest(count=count,keys=list(receipt)),self.assertRaises(ValueError):
                qualify.completion("test_pixelboats_submerged_navigation",f"PIXELBOATS_SUBMERGED_NAVIGATION: {count} checks, 0 failures\nPIXELBOATS_SUBMERGED_NAVIGATION_METRICS "+json.dumps(receipt)+"\n")
        receipt=copy.deepcopy(base);receipt["pixelboat_survey"]["minimum_immersion"]=.8798
        with self.assertRaises(ValueError):
            qualify.completion("test_pixelboats_submerged_navigation","PIXELBOATS_SUBMERGED_NAVIGATION: 6506 checks, 0 failures\nPIXELBOATS_SUBMERGED_NAVIGATION_METRICS "+json.dumps(receipt)+"\n")

    def test_ordinary_voyage_dialog_requires_durable_exact_paths_and_completed_restore(self):
        base=next(row["completion"] for row in self.report["results"] if row["name"]=="test_pixelboats_voyage_dialog")
        for change in (("checks",40),("source_revision","a"*39),("native_sha256","b"*63),("fresh_process",True),
                       ("dialog","restored",False),("dialog","saved_sha256","d"*63),("dialog","saved_native_tick",-1),
                       ("dialog","uses_documents",True),("dialog","initial_directory","/temporary/project/godot"),
                       ("dialog","selected_file","/temporary/project/godot/my retained voyage.cyboat"),
                       ("dialog","selected_file","/persistent/profile/../project/my retained voyage.cyboat"),
                       ("dialog","dialogs",[]),("dialog","dialogs",2,"directory","/persistent/profile"),
                       ("dialog","dialogs",0,"current_path","/persistent/profile/renamed.cyboat"),
                       ("dialog","dialogs",3,"saving",True)):
            receipt=copy.deepcopy(base);target=receipt
            for key in change[:-2]:target=target[key]
            target[change[-2]]=change[-1]
            with self.subTest(change=change),self.assertRaises(ValueError):
                qualify.completion("test_pixelboats_voyage_dialog","PIXELBOATS_VOYAGE_DIALOG_RESULT "+json.dumps(receipt)+"\nPIXELBOATS_VOYAGE_DIALOG: 41 checks, 0 failures\n")

    def test_authored_trench_requires_all_original_phases_body_ids_and_water(self):
        base=next(row["completion"] for row in self.report["results"] if row["name"]=="test_pixelboats_trench_workbench")
        for change in (("checks",33),("voyage","scene","mechanical_basin"),("voyage","extent",[512,512]),
                       ("voyage","final_water_quantity",41633341),("voyage","final_body_ids",list(range(2,9))),
                       ("voyage","exact_water",False),("voyage","ordinary_f9_controls",False),
                       ("voyage","loading_receipts",[]),("voyage","loading_receipts",0,"after","ballast",3.6),
                       ("voyage","loading_receipts",1,"after","trim",-.55),
                       ("voyage","loading_receipts",1,"before","shaft_power",421.),
                       ("voyage","loading_receipts",1,"unchanged",False),
                       ("voyage","loading_receipts",0,"target",317),
                       ("voyage","phases",1,"final_water_quantity",41633341),("voyage","phases",2,"observed_native_completions",0),
                       ("voyage","phases",0,"physical_ticks",1799),("voyage","phases",1,"native_ticks",1198),
                       ("voyage","phases",2,"requested_ticks",1799),("voyage","phases",3,"exact_water",False),
                       ("voyage","phases",1,"minimum_immersion",.9),("voyage","phases",1,"maximum_y",369.),
                       ("voyage","phases",2,"body","instance_id",2),
                       ("voyage","phases",3,"mean_y",315.),("voyage","phases",3,"machinery","water_mass",.01),
                       ("voyage","travel","horizontal_cells",120.)):
            receipt=copy.deepcopy(base);target=receipt
            for key in change[:-2]:target=target[key]
            target[change[-2]]=change[-1]
            with self.subTest(change=change),self.assertRaises(ValueError):
                qualify.completion("test_pixelboats_trench_workbench","PIXELBOATS_TRENCH_WORKBENCH_RESULT "+json.dumps(receipt)+"\n")

    def test_lab_requires_original_durations_steps_water_and_physical_outcomes(self):
        base=next(row["completion"] for row in self.report["results"] if row["name"]=="test_pixelboats_lab_campaign")
        for change in (("checks",191),("owners_retired",False),("experiments",base["experiments"][:-1]),
                       ("experiments",0,"duration",899),("experiments",1,"physical_ticks",1199),
                       ("experiments",2,"native_ticks",718),("experiments",4,"observations",479),
                       ("experiments",0,"history",899),("experiments",1,"history",901),
                       ("experiments",2,"consecutive_history",False),("experiments",2,"retained_water_ledger",False),
                       ("experiments",1,"final_quantity",18500761),("experiments",3,"original_body",False),
                       ("experiments",1,"maximum_weight",1.),("experiments",2,"minimum_weight",1.),
                       ("experiments",7,"peak_throttle",.5),("experiments",6,"minimum_payloads",1),
                       ("experiments",9,"maximum_water_mass",.1),("experiments",8,"final_y",float("nan"))):
            receipt=copy.deepcopy(base)
            target=receipt
            for key in change[:-2]: target=target[key]
            target[change[-2]]=change[-1]
            with self.subTest(change=change),self.assertRaises(ValueError):
                qualify.completion("test_pixelboats_lab_campaign","PIXELBOATS_LAB_CAMPAIGN_RESULT "+json.dumps(receipt)+"\n")

    def test_equipment_requires_original_submerged_load_and_physical_delivery(self):
        base=next(row["completion"] for row in self.report["results"] if row["name"]=="test_pixelboats_maritime_equipment")
        for field,value in (("completed",False),("body_count",11),("cargo_mass",.2),("cargo_instance",4),
                            ("winch_work",0.),("peak_load",float("nan")),("lifted",[420.,390.]),
                            ("delivered",[840.,360.]),("cargo_displacement",420.),("native_ticks",662),
                            ("final_line",{"state":"attached"})):
            receipt=copy.deepcopy(base)
            receipt["operation"][field]=value
            with self.subTest(field=field),self.assertRaises(ValueError):
                qualify.completion("test_pixelboats_maritime_equipment","PIXELBOATS_MARITIME_EQUIPMENT_RESULT "+json.dumps(receipt)+"\n")

    def test_authored_operations_require_real_rosters_and_motion(self):
        base = next(row["completion"] for row in self.report["results"] if row["name"] == "test_pixelboats_maritime_workbench")
        for field,value in (("route","long_coast"),("body_count",1),("peak_load",0.0),
                            ("target_after",[200.0,300.0]),("target_before",[float("nan"),300.0])):
            receipt = copy.deepcopy(base)
            receipt["operations"][0][field] = value
            with self.subTest(field=field),self.assertRaises(ValueError):
                qualify.completion("test_pixelboats_maritime_workbench", "PIXELBOATS_MARITIME_WORKBENCH_RESULT "+json.dumps(receipt)+"\n")

    def test_incomplete_failed_development_and_implicit_statuses_refuse(self):
        baseline=copy.deepcopy(self.report)
        for key,value in (("completed",False),("status","running"),("development",True),("schema","unknown")):
            with self.subTest(key=key):
                self.report=copy.deepcopy(baseline);self.report[key]=value;self.refused()
        self.report=copy.deepcopy(baseline);del self.report["development"];self.refused()

    def test_missing_and_duplicate_cases_refuse(self):
        baseline=copy.deepcopy(self.report)
        self.report["results"].pop(0);self.refused()
        self.report=baseline;self.report["results"].append(self.report["results"][0]);self.refused()

    def test_timeout_and_failure_cannot_appear_as_pass(self):
        baseline=copy.deepcopy(self.report)
        for key,value in (("returncode",1),("natural_completion",False),("status","timeout")):
            self.report=copy.deepcopy(baseline);self.report["results"][1][key]=value;self.refused()

    def test_mutated_original_log_refuses(self):
        (self.root / self.report["results"][1]["log"]).write_text("replacement output")
        self.refused()

    def test_rehashed_missing_assertion_footer_refuses(self):
        row=self.report["results"][1];log=self.root / row["log"]
        log.write_text("Process started but did not complete assertions\n")
        row["log_sha256"]=qualify.sha(log);self.refused()

    def test_runtime_diagnostic_with_success_footer_refuses(self):
        row=self.report["results"][1];log=self.root / row["log"]
        log.write_text(log.read_text()+"ERROR: Native force observation invalid\n")
        row["log_sha256"]=qualify.sha(log);self.refused()

    def test_forged_assertion_count_refuses(self):
        self.report["results"][1]["completion"]["checks"]=999;self.refused()

    def test_graphical_metadata_alone_cannot_hide_headless_runtime(self):
        row=self.report["results"][-1];log=self.root / row["log"]
        output=log.read_text().replace('"headless":false','"headless":true')
        log.write_text(output);row["log_sha256"]=qualify.sha(log)
        row["completion"]=qualify.completion(row["name"],output);self.refused()

    def test_graphical_command_must_use_display(self):
        self.report["results"][-1]["command"].append("--headless");self.refused()

    def test_log_escape_refuses_even_matching_bytes(self):
        outside=self.root / "sub";outside.mkdir()
        row=self.report["results"][1]
        log=outside / "outside.log";log.write_bytes((self.root / row["log"]).read_bytes())
        row["log"]="sub/outside.log";self.refused()

    def test_failed_and_duplicate_footers_refuse(self):
        for name,text in (
            ("test_pixelboats_worker","PIXELBOATS_WORKER: 23 checks, 1 failures\n"),
            ("test_pixelboats_actor_canvas","PIXELBOATS_ACTOR_CANVAS PASS checks=225 actual_physics_ticks=384 ordinary_canvas_presets=7 principal_vessel_types=5\n"),
            ("test_pixelboats_actor_canvas","PIXELBOATS_ACTOR_CANVAS PASS checks=225 actual_physics_ticks=288 ordinary_canvas_presets=7 principal_vessel_types=9\n"),
            ("test_pixelboats_hydromechanics","PIXELBOATS_HYDROMECHANICS: 0 checks, 0 failures\n"),
            ("test_pixelboats_water_driver","PIXELBOATS_WATER_DRIVER: PASS\n"),
            ("test_pixelboats_workbench",'PIXELBOATS_WORKBENCH_RESULT {"checks":1,"passed":true,"failures":["force missing"]}\n'),
            ("test_pixelboats_worker","PIXELBOATS_WORKER: 23 checks, 0 failures\n"*2)):
            with self.subTest(name=name),self.assertRaises(ValueError):qualify.completion(name,text)

    def test_checkpoint_requires_paused_body_and_resumed_material_witnesses(self):
        row = next(item for item in self.report["results"] if item["name"] == "test_pixelboats_checkpoint")
        footer = (self.root / row["log"]).read_text()
        for before, after in (("paused_body_publications=33", "paused_body_publications=0"),
                              ("body_counterexamples=3", "body_counterexamples=2"),
                              ("resumed_material_interaction=true", "resumed_material_interaction=false"),
                              (" paused_body_publications=33 body_counterexamples=3 resumed_material_interaction=true", "")):
            with self.subTest(field=before), self.assertRaises(ValueError):
                qualify.completion("test_pixelboats_checkpoint", footer.replace(before, after))
        with self.assertRaises(ValueError):
            qualify.completion("test_pixelboats_checkpoint", footer + footer)

    def test_legacy_import_requires_known_predecessor_and_actual_steps(self):
        footer = "PIXELBOATS_LEGACY_IMPORT PASS checks=34 actual_physics_ticks=12 source_commit=99a28299703b94bb4403b27c2cfcd88852e134f1\n"
        for before,after in (("checks=34","checks=33"),("actual_physics_ticks=12","actual_physics_ticks=0"),("99a28299703b94bb4403b27c2cfcd88852e134f1","a"*40)):
            with self.subTest(field=before), self.assertRaises(ValueError):
                qualify.completion("test_pixelboats_legacy_import",footer.replace(before,after))

    def test_principal_graphics_require_real_renderer_owned_views_and_offscreen_steps(self):
        base = next(row["completion"] for row in self.report["results"] if row["name"] == "test_pixelboats_large_world_display")
        for field,value in (("headless",True),("offscreen_native_ticks",10),("owners_retired",False),("views",base["views"][:9])):
            receipt = copy.deepcopy(base)
            receipt[field] = value
            with self.subTest(field=field), self.assertRaises(ValueError):
                qualify.completion("test_pixelboats_large_world_display","PIXELBOATS_LARGE_WORLD_DISPLAY_RESULT "+json.dumps(receipt)+"\n")
        receipt = copy.deepcopy(base)
        for view in receipt["views"]: view["screenshot_sha256"] = "0"*64
        with self.assertRaises(ValueError):
            qualify.completion("test_pixelboats_large_world_display","PIXELBOATS_LARGE_WORLD_DISPLAY_RESULT "+json.dumps(receipt)+"\n")

    def test_maritime_graphics_require_finite_clocks_and_valid_acknowledgements(self):
        base = next(row["completion"] for row in self.report["results"] if row["name"] == "test_pixelboats_large_world_display")
        for field,value in (("frame_wall_ms",{}),("native_step_ms",{"count":0}),("pending_compact_enabled",True), ("play_native_ticks",178),("play_native_ticks",179),("play_native_ticks",180.0),("play_physical_ticks",179)):
            receipt = copy.deepcopy(base)
            receipt["performance"][field] = value
            with self.subTest(field=field),self.assertRaises(ValueError):
                qualify.completion("test_pixelboats_large_world_display","PIXELBOATS_LARGE_WORLD_DISPLAY_RESULT "+json.dumps(receipt)+"\n")
        for field,value in (("rectangles",32769),("acknowledged_serial",999)):
            receipt = copy.deepcopy(base)
            receipt["publication_trace"][0][field] = value
            with self.subTest(field=field),self.assertRaises(ValueError):
                qualify.completion("test_pixelboats_large_world_display","PIXELBOATS_LARGE_WORLD_DISPLAY_RESULT "+json.dumps(receipt)+"\n")

    def test_principal_journey_requires_actual_control_admission(self):
        base = next(row["completion"] for row in self.report["results"] if row["name"] == "test_pixelboats_large_world")
        for field in ("neutral_input_rearmed", "pilot_control_acknowledged"):
            receipt = dict(base)
            receipt[field] = False
            with self.subTest(field=field), self.assertRaises(ValueError):
                qualify.completion("test_pixelboats_large_world","PIXELBOATS_LARGE_WORLD_RESULT "+json.dumps(receipt)+"\n")

    def test_breach_aperture_requires_complete_actual_solver_population_and_conservative_mechanisms(self):
        base=aperture_receipt()
        mutations=(("checks",18056),("checks",True),("failures",False),("completed",False),
                   ("records",base["records"][:-1]),("records",base["records"]+[base["records"][0]]),
                   ("source_revision","short"),("native_sha256",""),
                   ("records",0,"observed_solver","pressure_flow_v1"),("records",8,"obstruction","solid"),
                   ("records",0,"ticks",221),("records",0,"quantity_per_cell",0),
                   ("records",0,"blocked_quantity",21419),("records",0,"blocked_external",5095411),
                   ("records",0,"exact_water",False),("records",0,"air_quantity",21420),
                   ("records",0,"water_quantity",16652),("records",0,"external",0),
                   ("records",0,"before_ledger",{}),("records",0,"blocked_ledger","breach_discharge",1),
                   ("records",0,"air_ledger","breach_discharge",0),("records",0,"water_ledger","breach_ingress",0))
        for change in mutations:
            receipt=copy.deepcopy(base);target=receipt
            for key in change[:-2]:target=target[key]
            target[change[-2]]=change[-1]
            with self.subTest(change=change),self.assertRaises(ValueError):
                qualify.completion("test_pixelboats_breach_aperture",aperture_log(receipt))
        with self.assertRaises(ValueError):
            qualify.completion("test_pixelboats_breach_aperture",aperture_log(base)*2)

    def test_breach_aperture_receipt_must_match_campaign_source_and_native(self):
        baseline=copy.deepcopy(self.report)
        for field,value in (("source_revision","c"*40),("native_sha256","d"*64)):
            self.report=copy.deepcopy(baseline)
            row=next(row for row in self.report["results"] if row["name"]=="test_pixelboats_breach_aperture")
            receipt=copy.deepcopy(row["completion"]);receipt[field]=value
            output=aperture_log(receipt);log=self.root/row["log"];log.write_text(output)
            row.update(completion=qualify.completion(row["name"],output),log_sha256=qualify.sha(log))
            with self.subTest(field=field):self.refused()

    def test_breach_head_requires_observed_partial_columns_true_air_boundaries_and_budget_custody(self):
        base=breach_head_receipt()
        mutations=(("checks",23053),("checks",True),("failures",False),("completed",False),
                   ("records",base["records"][:-1]),("records",base["records"]+[base["records"][0]]),
                   ("source_revision","short"),("native_sha256",""),("records",0,"observed_solver","other"),
                   ("records",0,"ticks",120),("records",0,"quantity_per_cell",1024),
                   ("records",0,"internal_cells",[0]*168),("records",0,"column",base["records"][0]["column"][:16]),
                   ("records",0,"column",0,"quantity",255),("records",0,"column",0,"wet",1.),
                   ("records",3,"external_head",15.),("records",0,"internal_head",0.),
                   ("records",0,"expected_budget",0.),("records",0,"accounted_budget",0.),
                   ("records",0,"breach_credit_after",0.),("records",0,"entered",0),
                   ("records",0,"quantity_after",10710),("records",0,"external_after",0),
                   ("records",0,"exact_water",False),("records",0,"breach_credit_before",1.))
        for change in mutations:
            receipt=copy.deepcopy(base);target=receipt
            for key in change[:-2]:target=target[key]
            target[change[-2]]=change[-1]
            with self.subTest(change=change),self.assertRaises(ValueError):
                qualify.completion("test_pixelboats_breach_head",breach_head_log(receipt))
        with self.assertRaises(ValueError):
            qualify.completion("test_pixelboats_breach_head",breach_head_log(base)*2)

    def test_breach_head_receipt_must_match_campaign_source_and_native(self):
        baseline=copy.deepcopy(self.report)
        for field,value in (("source_revision","c"*40),("native_sha256","d"*64)):
            self.report=copy.deepcopy(baseline)
            row=next(row for row in self.report["results"] if row["name"]=="test_pixelboats_breach_head")
            receipt=copy.deepcopy(row["completion"]);receipt[field]=value
            output=breach_head_log(receipt);log=self.root/row["log"];log.write_text(output)
            row.update(completion=qualify.completion(row["name"],output),log_sha256=qualify.sha(log))
            with self.subTest(field=field):self.refused()

    def test_reef_recovery_requires_original_phases_and_physical_custody(self):
        base=reef_recovery_receipt()
        changes=(("checks",25),("source_revision","short"),("operation","final_body_ids",list(range(2,13))),
            ("operation","ordinary_f9_controls",False),("operation","final_water_quantity",1),
            ("operation","aperture_geometry_clearance",1.),("operation","initial_casualty","water_mass",1.),
            ("operation","initial_casualty","parameters","thrust_multiplier",1.),("operation","final_cargo","mass",1.5),
            ("operation","phases",0,"physical_ticks",1199),("operation","phases",0,"settled_observations",299),
            ("operation","phases",0,"terrain_contact_frames",30),("operation","phases",0,"settled_mean_y",313.),
            ("operation","phases",0,"machinery","water_mass",.9),("operation","phases",0,"machinery","attached_mass",7.932),
            ("operation","phases",1,"machinery","parameters","ballast",0.),("operation","phases",1,"machinery","gravity_multiplier",.2),
            ("operation","phases",1,"body","instance_id",4),("operation","phases",1,"body","force_limit",100.),
            ("operation","phases",1,"settled_mean_y",309.),("operation","phases",1,"terrain_contact_frames",10),
            ("operation","phases",1,"machinery","water_mass",.01),("operation","phases",1,"machinery","flood_settings","bilge",False))
        for change in changes:
            receipt=copy.deepcopy(base);target=receipt
            for key in change[:-2]:target=target[key]
            target[change[-2]]=change[-1]
            with self.subTest(change=change),self.assertRaises(ValueError):
                qualify.completion("test_pixelboats_reef_recovery",reef_recovery_log(receipt))

    def test_reef_source_identity_and_extended_marine_populations_are_required(self):
        baseline=copy.deepcopy(self.report)
        for field,value in (("source_revision","c"*40),("native_sha256","d"*64)):
            self.report=copy.deepcopy(baseline);row=next(r for r in self.report["results"] if r["name"]=="test_pixelboats_reef_recovery")
            receipt=copy.deepcopy(row["completion"]);receipt[field]=value;output=reef_recovery_log(receipt)
            log=self.root/row["log"];log.write_text(output);row.update(completion=qualify.completion(row["name"],output),log_sha256=qualify.sha(log))
            with self.subTest(field=field):self.refused()
        marine=next(r["completion"] for r in baseline["results"] if r["name"]=="test_pixelboats_marine_voyage")
        for child,count in ((False,38),(True,56.)):
            receipt=copy.deepcopy(marine);(receipt["child"] if child else receipt)["checks"]=count
            with self.subTest(child=child),self.assertRaises(ValueError):
                qualify.completion("test_pixelboats_marine_voyage","PIXELBOATS_MARINE_VOYAGE_RESULT "+json.dumps(receipt)+"\n")

    def test_package_application_skips_only_duplicate_long_campaigns(self):
        self.assertEqual(set(qualify.FOCUSED)-set(qualify.PACKAGED_FOCUSED),
                         {"test_pixelboats_large_world_native","test_pixelboats_large_world"})
        self.assertTrue({"test_pixelboats_workbench","test_pixelboats_large_world_display", "test_pixelboats_voyage_principal",
                         "test_pixelboats_renaissance_mechanics","test_pixelboats_legacy_import"}.issubset(qualify.PACKAGED_FOCUSED))

    def test_cruise_requires_real_steps_and_finite_measurements(self):
        row = next(row for row in self.report["results"] if row["name"] == "test_pixelboats_cruise")
        baseline = copy.deepcopy(row["completion"])
        for field,value in (("physical_steps",599),("steady_seconds",4.9),("steady_vx_p50",float("nan")),("end",[960.0,96.0])):
            broken = copy.deepcopy(baseline)
            broken["trials"][0][field] = value
            with self.subTest(field=field), self.assertRaises(ValueError):
                qualify.completion("test_pixelboats_cruise","PIXELBOATS_CRUISE_RESULT "+json.dumps(broken)+"\n")

    def test_cruise_requires_complete_control_and_clock_receipt(self):
        row = next(row for row in self.report["results"] if row["name"] == "test_pixelboats_cruise")
        baseline = copy.deepcopy(row["completion"])
        for field,value in (("checks",36),("checks",True),("suite","other"),
                            ("semantic_delta",1.0/30.0),("semantic_delta",float("nan")),
                            ("settling_steps_per_trial",0),("settling_steps_per_trial",180.0)):
            broken = dict(baseline)
            broken[field] = value
            with self.subTest(field=field,value=value), self.assertRaises(ValueError):
                qualify.completion(row["name"],"PIXELBOATS_CRUISE_RESULT "+json.dumps(broken)+"\n")
        for field in ("checks","suite","semantic_delta","settling_steps_per_trial"):
            broken = dict(baseline)
            del broken[field]
            with self.subTest(missing=field), self.assertRaises(ValueError):
                qualify.completion(row["name"],"PIXELBOATS_CRUISE_RESULT "+json.dumps(broken)+"\n")

    def test_rehashed_cruise_requires_source_identity(self):
        baseline = copy.deepcopy(self.report)
        for source in (None,"wrong-source","c"*40):
            self.report = copy.deepcopy(baseline)
            row = next(row for row in self.report["results"] if row["name"] == "test_pixelboats_cruise")
            receipt = dict(row["completion"],source_revision=source)
            output = "PIXELBOATS_CRUISE_RESULT "+json.dumps(receipt)+"\n"
            log = self.root / row["log"]
            log.write_text(output)
            row.update(log_sha256=qualify.sha(log),completion=qualify.completion(row["name"],output))
            with self.subTest(source=source):
                self.refused()

    def test_principal_voyage_requires_canvas_and_restored_distant_edit(self):
        row = next(row for row in self.report["results"] if row["name"] == "test_pixelboats_voyage_principal")
        for field,value in (("saved_extent",[512,512]),("restored_far_edge_confirmed",False),("principal_world",False)):
            receipt = dict(row["completion"])
            receipt[field] = value
            with self.subTest(field=field), self.assertRaises(ValueError):
                qualify.completion(row["name"],"PIXELBOATS_VOYAGE_RESULT "+json.dumps(receipt)+"\n")

    def test_principal_voyage_has_its_own_required_process_chain(self):
        self.report["results"] = [row for row in self.report["results"] if row["name"] != "test_pixelboats_voyage_principal_create"]
        self.refused()

    def test_principal_original_handoff_bytes_are_required(self):
        (self.root / "principal-voyage.cyboat").write_bytes(b"different principal saved state")
        self.refused()

    def test_voyage_requires_creator_process(self):
        self.report["results"] = [row for row in self.report["results"] if row["name"] != "test_pixelboats_voyage_create"]
        self.refused()

    def test_voyage_original_handoff_bytes_are_required(self):
        (self.root / "wet-voyage.cyboat").write_bytes(b"different saved state")
        self.refused()

    def test_rehashed_voyage_from_another_runtime_refuses(self):
        row = next(row for row in self.report["results"] if row["name"] == "test_pixelboats_voyage")
        receipt = dict(row["completion"], native_sha256="c"*64)
        output = "PIXELBOATS_VOYAGE_RESULT "+json.dumps(receipt)+"\n"
        log = self.root / row["log"]
        log.write_text(output)
        row.update(log_sha256=qualify.sha(log), completion=qualify.completion(row["name"],output))
        self.refused()


class SealedExtraction(unittest.TestCase):
    def setUp(self):
        self.temporary=tempfile.TemporaryDirectory();self.addCleanup(self.temporary.cleanup)
        self.root=Path(self.temporary.name)
        self.candidate={"source_commit":"a"*40,"source_tree":"b"*40,"sha256":"c"*64}
        self.archive=self.root / "evaluator.zip";self.receipt=self.root / "evaluator.json"
        self.args=SimpleNamespace(archive=self.archive,receipt=self.receipt,output=self.root / "extracted",
            expected_source=self.candidate["source_commit"],candidate=self.root / "candidate")
        self.manifest=b'{"complete":"payload"}\n'

    def seal(self,names=()):
        with zipfile.ZipFile(self.archive,"w") as archive:
            archive.writestr("candidate-manifest.json",self.manifest)
            for name in names:archive.writestr(name,b"payload")
        self.record={"schema":"cybersand-pixelboats-package-v1",**self.candidate,
            "native_sha256":self.candidate["sha256"],"archive_sha256":qualify.sha(self.archive),
            "manifest_sha256":qualify.hashlib.sha256(self.manifest).hexdigest()}
        qualify.write(self.receipt,self.record)

    def execute(self):
        with patch.object(package.custody,"candidate",return_value=self.candidate), \
                patch.object(package.custody,"verify_package",return_value={}):package.extract(self.args)

    def test_fresh_exact_archive_extracts(self):
        self.seal();self.execute();self.assertEqual((self.args.output / "candidate-manifest.json").read_bytes(),self.manifest)

    def test_source_mismatch_refuses_before_extraction(self):
        self.seal();self.args.expected_source="d"*40
        with self.assertRaises(ValueError):self.execute()
        self.assertFalse(self.args.output.exists())

    def test_runtime_mismatch_refuses_before_extraction(self):
        self.seal();self.record["native_sha256"]="d"*64;qualify.write(self.receipt,self.record)
        with self.assertRaises(ValueError):self.execute()
        self.assertFalse(self.args.output.exists())

    def test_changed_archive_refuses(self):
        self.seal();self.archive.write_bytes(self.archive.read_bytes()+b"changed")
        with self.assertRaises(ValueError):self.execute()

    def test_existing_extraction_directory_refuses(self):
        self.seal();self.args.output.mkdir()
        with self.assertRaises(ValueError):self.execute()

    def test_parent_absolute_windows_and_duplicate_paths_refuse(self):
        for names in (("../outside",),("/absolute",),("C:/absolute",),("dir\\escape",),("case","CASE")):
            with self.subTest(names=names):
                self.seal(names)
                with self.assertRaises(ValueError):self.execute()
                self.assertFalse(self.args.output.exists())


if __name__=="__main__":unittest.main()
