# Design

## The model

About 8.18 x 2.55 x 1.92 m, front towards +X. Separate meshes: `Hood`, four wheels, grille, bumpers, headlights, tail lights, door handles, logo. Doors and trunk lid are part of the body, so the trunk is an interaction point, as on every other car. Wheel radius 0.444 m, wheelbase 5.11 m, track 1.99 m.

## Decisions

- **RigidBody3D with `carscript.gd`, not VehicleBody3D.** All other vehicles work this way, and the drivetrain, damage, towing and parts systems expect it.
- **V8.** It is the largest Kingsley saloon (about 2.1 t) with a 2.8 m hood. The Eldoro already has the I6 and the Impaler the V6. The V6 and I6 stay available for swaps, as on the Eldoro.
- **Handling from the Eldoro**, scaled for the higher mass: spring rate, damping and brakes keep about the same ratio to mass.
- **One convex collision hull** in the outline of the body, like the Billiard, Rancher and Sedan. Attachments, towing and recovery read a single `CollisionShape3D`, so the hull is not split. It bridges the angle between hood and windshield and between rear window and trunk.
- **Logo from the main glTF.** It already holds the same mesh as `logo.gltf`, flush on the tail panel. `logo.gltf` itself carries the Eldoro's position, 0.75 m behind this car, and adding it would draw the logo twice. The Impaler does the same.
- **No lights.** No vehicle in the game has working lights; the headlights are only visible parts.
- **Engine bay and mounts** come from `tools/fit_engine_bays.gd`.
