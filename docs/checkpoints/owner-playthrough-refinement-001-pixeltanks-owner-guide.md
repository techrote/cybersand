# PixelTanks: ordinary owner evaluation

**Experimental / Draft / HOLD.** This route exercises the corrected full-size
Excavator through the ordinary Workshop. The recorded reference delivers **128
native cells**, stays within **7.72 degrees** of upright and takes **5,497 fixed
coupled turns**. Manual timing can change the collected amount and duration.
Source and qualification details are in the
[tank checkpoint](owner-playthrough-refinement-001-pixeltanks.md).

## Set up the recorded route

Open **PixelTanks** from the launcher. Select **excavator**,
**Raycast virtual tracks · Mechanogenesis**, **Owner Workyard**, and
**512 h × 1024 w**. Click **Build selected world**. If the top control says
**Play · P**, press P to run. Enable **Precision drive**. Keep Foot friction at
the reference value **0.85** for this first comparison.

Press **F3** to open Engineering and the physical overlays. The position readout
helps locate the loading point near x=200 and the receiver near x=100. The cyan
cross shows the actual assembly centre of mass, including tools and cargo;
scroll the Engineering text to **Actual load balance** for the values. The
bottom HUD shows cargo, drive/equipment mode, brake latch and feet contact.

## Collect, carry and deposit

1. Press **H** to latch the brake. The button must read **Release brake · H** and
   the HUD must say **BRAKE LATCHED**. Click **Carry pose** and wait until the arm
   settles upright; the reference allowed eight simulated seconds.
2. **Press Tab back to Drive.** Pose buttons enter Equipment mode, where A/D move
   the stick. Press H to release the latch, hold **D** to approach the borrow
   bank, then release D near **x=200**. Press H to latch again.
3. Press **O** to deploy the supports. Wait until the HUD reports **2/2 feet
   touching**; the reference allowed four simulated seconds. The tracks may be
   clear of the ground while the feet support the machine.
4. Click **Cut pose**, then hold **M** to collect real material from the bank.
   Release M when the cargo counter reaches about **128 cells**.
5. Click **Carry pose** and wait for the powered lift to settle; the reference
   allowed ten simulated seconds. Confirm the load is clear of the ground.
   Press O to stow the feet and wait for them to retract.
6. **Press Tab back to Drive**, then H to release. Hold **A** to reverse toward
   the receiver near **x=100**. Release A and press H to latch.
7. Press O to deploy the supports. Click **Place pose**, wait for the arm to
   settle, then hold **N** until the cargo count reaches **zero**. Release N and
   allow the deposited pile to settle.
8. Confirm the machine remains upright, the pile is visible, the bucket is empty
   and the latch is still indicated. Use **Export log** to retain the run. If a
   turn refuses or the physical outcome fails, preserve that first interval and
   its displayed reason before rebuilding; use P to pause for inspection.

These are the same visible controls used by the recorded regression. Its mouse
events and physical key packets pass through the production input reader. The
reference uses an offline fixed clock, so its screenshot FPS values are not a
measurement of ordinary play speed on your machine.

## Brake, support and retained comparison checks

The latch stays engaged across Tab and focus changes. **Down** is still a held
brake in Equipment mode; **S** operates the boom there. H deliberately releases
the latch. Save and reopen a latched machine to check continuation. The **Foot
friction** control accepts 0–1 and changes the real foot contacts immediately;
compare 0.85 with 1.0 while observing drift, then return to 0.85 for the reference
route. Friction and brake demand remain finite physical controls.

The original **Granular Laboratory** and **Suspension Laboratory** remain useful
failure comparisons. Rebuild Scout, Mammoth and Centipede separately, record the
same approach controls and keep any stall, snag or overturn in the report.
Centipede's climbing remains the positive comparator. Scout/Mammoth bank climbing
and abrupt cliff landings are **unresolved**. The new Workyard's small stair route
and loose bed are available for follow-up, but completing the loading cycle does
not establish success on those harder routes. Full 512-cell loads, steep loaded
travel and universal rear-wheel snag correction are also unqualified.

Record the evaluator/source identifier, vehicle and world, architecture, canvas,
Precision drive and Terrain assist states, cargo, support and latch state, and
the first visible failure. Preserve the original Amphibian Water and Centipede
climbing comparisons when assessing broader vehicle changes.
