# Spec Delta

## Purpose

Extends the engine-speed capability from `improve-manual-transmission` with the rate at which engine speed falls, which this change needs because light acceleration makes the needle hang at its cap.

## ADDED Requirements

### Requirement: Engine speed falls faster than it rises

The system SHALL move engine speed toward a lower target at a separate, faster convergence rate (`rpm_fall_response`, default 8.0) than it uses for a rising target (`rpm_response`, default 3.0), so releasing the accelerator drops the needle promptly instead of letting it hang.

#### Scenario: Throttle released in neutral

- **WHEN** the throttle is released with the engine running, the clutch released and engine speed at `redline_rpm`
- **THEN** engine speed falls toward `idle_rpm` at `rpm_fall_response`, reaching idle noticeably sooner than it took to rise

#### Scenario: Coupled running is unaffected

- **WHEN** the clutch is engaged and the engine is following the driveline down
- **THEN** engine speed still converges at `coupled_rpm_response`, so the fall rate is set by the wheels as before

#### Scenario: Engine switched off

- **WHEN** the engine is switched off while running
- **THEN** engine speed falls toward zero at `rpm_fall_response` rather than `rpm_response`

#### Scenario: Rising is unchanged

- **WHEN** the target is above the current engine speed
- **THEN** engine speed still converges at `rpm_response`, so a rise is not made abrupt
