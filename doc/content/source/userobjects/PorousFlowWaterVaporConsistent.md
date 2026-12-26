# PorousFlowWaterVaporConsistent

!syntax description /UserObjects/PorousFlowWaterVaporConsistent

## Description

`PorousFlowWaterVaporConsistent` is a pressure-enthalpy fluid state for water and steam
derived from [PorousFlowWaterVapor](PorousFlowWaterVapor.md), for simulations in which water
crosses the boiling curve: the saturated-liquid and saturated-vapor enthalpies, $h_l(p)$ and
$h_v(p)$. It changes the single-phase states next to $h_l$ and $h_v$ in two independent
ways. Each is controlled by a parameter, and both are on by default. The
two-phase state $h_l < h < h_v$, and pressures outside the two-phase range (below the triple
point or above the critical point), are computed exactly as in
[PorousFlowWaterVapor](PorousFlowWaterVapor.md).

### Single-phase temperature (`consistent_temperature`)

[PorousFlowWaterVapor](PorousFlowWaterVapor.md) evaluates the single-phase temperature with
the IAPWS-IF97 backward equation $T(p, h)$. The backward equation agrees with the forward
equation $h(p, T)$ only to about 25 mK, so for $h$ just below $h_l$ (or just above $h_v$) it
can return a temperature on the wrong side of the saturation temperature $T_{sat}(p)$. The
forward property calls then switch IAPWS-IF97 region: liquid is given the density and
internal energy of steam, or steam those of liquid. At 12 MPa, for example, liquid within
about 120 J/kg below $h_l$ is given a density of 70 kg/m$^3$ instead of 655 kg/m$^3$, and at
10 MPa steam within about 50 J/kg above $h_v$ is given a density of 688 kg/m$^3$ instead of
55 kg/m$^3$.

With `consistent_temperature = true`, the single-phase temperature is the root of the forward
equation

\begin{equation*}
  h(p, T) = h,
\end{equation*}
found by Newton's method and kept below $T_{sat}(p)$ for liquid and above it for steam. Its
derivatives follow from the implicit function theorem,
$\partial T / \partial h = 1/c_p$ and
$\partial T / \partial p = -(\partial h / \partial p)_T / c_p$.
Temperatures outside the range of the water properties (273.15 K to 2273.15 K), which only
Newton trial points far from the solution reach, are clamped to that range instead of raising
an error, so that the residual stays finite and the line search can back off.

### Properties of the absent phase (`saturated_absent_phase`)

In a single-phase state, [PorousFlowWaterVapor](PorousFlowWaterVapor.md) gives the absent
phase zero density and enthalpy. The absent phase has zero saturation and so zero relative
permeability at the nodes, but its density still enters the gravity term of its Darcy flux at
the quadrature points. As a result, the flux of liquid next to a quadrature point in the
steam state (or of steam next to a quadrature point in the liquid state) changes
discontinuously when that quadrature point crosses $h_v$ (or $h_l$).

With `saturated_absent_phase = true`, the absent phase is given the properties of the
saturated phase at the same pressure, which are continuous with the two-phase state at $h_l$
and $h_v$. Its saturation remains zero.

With both parameters set to `false`, this object gives the same results as
[PorousFlowWaterVapor](PorousFlowWaterVapor.md), except that on that path, and at pressures
outside the two-phase range, a state in IAPWS-IF97 region 5 (above 1073.15 K, at pressures up
to 50 MPa) raises an exception, so that the nonlinear solve fails and the time step is cut.
Newton trial points can reach region 5 next to a hot intrusion.

## Example Input Syntax

The following input evaluates the fluid state along a line of enthalpy across the boiling
curve, and is used to test that the phase properties are continuous at $h_l$ and $h_v$:

!listing test/tests/porous_flow_water_vapor/boiling_curve.i block=UserObjects

An example in which a 300 m column of hot liquid water flashes to steam as its top is
depressurized from 3 MPa to 0.5 MPa, with mass and energy balance and mesh refinement checks, is
[Depressurization of a hot liquid-water column](examples/pressure_column.md).

!syntax parameters /UserObjects/PorousFlowWaterVaporConsistent

!syntax inputs /UserObjects/PorousFlowWaterVaporConsistent

!syntax children /UserObjects/PorousFlowWaterVaporConsistent
