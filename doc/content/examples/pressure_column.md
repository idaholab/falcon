# Depressurization of a hot liquid-water column

This example models a 300 m column of hot liquid water whose top is depressurized below the
saturation pressure, so that the upper part of the column flashes to steam. It uses the
pressure-enthalpy formulation of MOOSE's
[porous flow module](https://mooseframework.inl.gov/modules/porous_flow/index.html), with liquid
pressure and total H$_2$O specific enthalpy as the primary variables, and the
[PorousFlowWaterVaporConsistent.md] fluid state, so that nodes cross the boiling curve
between the liquid and two-phase states during the run.

## Problem Description

The column is 1 m wide and 300 m high, discretized with 1 $\times$ 120 elements (2.5 m), with
gravity acting downward. The rock has a porosity of 0.1, an isotropic permeability of
$10^{-12}$ m$^2$, a density of 2500 kg/m$^3$, a specific heat capacity of 1200 J/(kg K) and a
thermal conductivity of 2.5 W/(m K). The relative permeabilities are linear (Corey exponent 1),
with a residual liquid saturation of 0.3 and no residual vapor saturation, and the capillary
pressure is zero. Water properties come from IAPWS-IF97 ([Water97FluidProperties.md]).

Initially the column is liquid water at 500 K, in hydrostatic equilibrium with a pressure of
3.0 MPa at the top and 5.45 MPa at the bottom:

\begin{equation}
  p_0(y) = 3.0~\text{MPa} + \rho_0 g (300~\text{m} - y),
\end{equation}

with $\rho_0 = 831.66$ kg/m$^3$. Since the saturation pressure at 500 K is 2.64 MPa, the whole
column is initially liquid. The initial enthalpy is computed from $p_0$ and $T = 500$ K.

The boundary conditions are:

- Top: a vent to an outside pressure $p_{ext}(t)$, which falls linearly from 3.0 MPa to
  0.5 MPa over the first $10^6$ s (11.6 days) and is then held. Each phase leaves or enters the
  top at the rate $\rho_\alpha k k_{r,\alpha} (p_\alpha - p_{ext}) / (\mu_\alpha \cdot 1~\text{m})$
  and carries its own enthalpy ([PorousFlowPiecewiseLinearSink.md]), so the state at the top
  node is not prescribed.
- Bottom: the initial pressure, 5.448 MPa, and the enthalpy of liquid water at 500 K and that
  pressure, 976.09 kJ/kg, are held fixed, so hot liquid water can flow in from below.
- Sides: no flow and insulated.

When $p_{ext}$ falls below 2.64 MPa, the water at the top of the column boils. The
pressure drop propagates downward, the boiling front follows it, and the water that flows in
at the bottom replaces the mass lost through the vent.

The mass and energy balances use the standard porous flow kernels
([PorousFlowMassTimeDerivative.md], [PorousFlowAdvectiveFlux.md],
[PorousFlowEnergyTimeDerivative.md], [PorousFlowHeatAdvection.md] and
[PorousFlowHeatConduction.md]). The run covers 1 year, with a time step that starts at
1000 s and doubles after each step up to $10^5$ s ([IterationAdaptiveDT.md]). Each step is
solved with Newton's method, a direct (MUMPS LU) linear solver and the `l2` line search.

## Running the Example

The input file is
[examples/pressure_column/pressure_column.i](examples/pressure_column/pressure_column.i):

```
falcon-opt -i pressure_column.i
```

The 1 year run takes about 10 minutes on one processor: 325 time steps, 3 of which were
repeated with half the time step after Newton's method did not converge in 50 iterations.

## Results

The outside pressure falls below 2.64 MPa after 1.7 days, and the first steam appears in the
top element after 2.6 days. The boiling front then moves down with the pressure drop and
reaches a depth of 110 m after 15 days, shortly after the outside pressure reaches its final
value, and stays there for the rest of the year ([pressure_column_sv]). Below 110 m the
pressure stays above the saturation pressure of the 500 K liquid, so the water there stays
liquid. In the two-phase zone the temperature follows the saturation curve
([pressure_column_pt]), from 500 K at the boiling front to 431 K in the top element. The
pressure at the top node is 0.54 MPa at 1 year.

The highest vapor saturation, 0.61, is reached in the top element after 11 days; at 1 year it
is 0.55 there. At 1 year, steam fills 7.3% of the pore volume of the column but makes up only
0.06% of the water mass (14.4 kg of 23,384 kg per meter out of plane), because in this
pressure range saturated liquid water is 60 to 320 times denser than saturated steam. The column has lost 1,600 kg
of its initial 24,984 kg of water per meter.

Liquid elements are always subcooled (by at least 0.30 K), elements whose four nodes are all
two-phase are within 0.044 K of the saturation temperature at their mean pressure, and no
element becomes superheated steam.

!media media/pressure_column_pt_diagram.png
  id=pressure_column_pt
  style=width:100%;margin-left:auto;margin-right:auto;
  caption=Left: phase diagram of water, with the initial state of the column. Right: temperature
    of every element against its mean pressure at six times, colored by vapor saturation, with
    the IAPWS-IF97 saturation line.

!media media/pressure_column_vapor_saturation.png
  id=pressure_column_sv
  style=width:80%;margin-left:auto;margin-right:auto;
  caption=Vapor saturation as a function of depth and time.

## Verification

### Mass and energy balance

The input [examples/pressure_column/balance_addon.i](examples/pressure_column/balance_addon.i)
adds the flow rates through the top and the bottom of the column to the output. The rates
through the top are the residuals of the four sink boundary conditions. The rates through the
bottom are the residuals of the kernels at the bottom nodes, where the pressure and enthalpy
are fixed. Over each time step, the change in the stored water mass, and in the stored energy
(rock included), must equal the time step times the inflow at the bottom minus the outflow at
the top:

```
falcon-opt -i pressure_column.i balance_addon.i Outputs/file_base=balance
python check_balance_column.py balance.csv
```

Over the year, $1.44 \times 10^6$ kg of water per meter flows through the column, 58 times the
water it holds. The balance error summed over all time steps is $4 \times 10^{-10}$ of the
outflow for mass and $2 \times 10^{-10}$ for energy ([pressure_column_balance]).

From 87.7 days on, every time step starts with a residual below the nonlinear tolerance
(`nl_abs_tol` = $10^{-7}$), takes no Newton iteration, and leaves the solution unchanged: the
column has reached a steady state to within that tolerance. The balance error of those steps,
about $1.5 \times 10^{-6}$ kg and 1.5 J per meter per step, is the residual left below the
tolerance.

!media media/pressure_column_balance.png
  id=pressure_column_balance
  style=width:100%;margin-left:auto;margin-right:auto;
  caption=Water mass (left) and energy (right) leaving through the top, change in storage and
    balance error in each time step.

### Mesh refinement

The same input was run with 60, 120, 240 and 480 elements, keeping the 1 m width and the same
time-step settings:

```
for n in 60 120 240 480; do
  mkdir -p ny$n
  falcon-opt -i pressure_column.i balance_addon.i Mesh/gen/ny=$n Outputs/file_base=ny$n/solution
done
python compare_refinement.py refinement.png ny60 ny120 ny240 ny480
```

At 1 year, the vapor mass is 14.58, 14.42, 14.33 and 14.29 kg per meter, the liquid mass is
23,338, 23,369, 23,385 and 23,394 kg per meter, and the depth at which the vapor saturation
drops below 0.1 is 73.12, 72.25, 71.80 and 71.58 m. Each refinement about halves the change
(the ratios of successive differences are 1.9 to 2.0), so the results converge at first order.
The 120-element results of this example are within 1.3% (vapor mass), 0.14% (liquid mass) and
0.9 m (depth) of the values extrapolated from the two finest meshes. At 11.6 days the vapor
mass (18.95, 18.52, 18.25 and 18.13 kg per meter) converges in the same way.

While the boiling front moves down, the profiles differ mainly in the top few elements
(3 days in [pressure_column_refinement]), and the vapor mass at 3 days does not change
monotonically with the mesh (2.69, 2.30, 2.42 and 2.29 kg per meter). The time steps are not
refined with the mesh. The runs take 4, 10, 21 and 48 minutes on one processor, with 0, 3, 4
and 6 failed solves.

!media media/pressure_column_refinement.png
  id=pressure_column_refinement
  style=width:100%;margin-left:auto;margin-right:auto;
  caption=Vapor saturation in the top 150 m at 3, 6 and 11.6 days and 1 year (left), and vapor
    mass over the first 40 days (right), with 60, 120, 240 and 480 elements.

## Input File

!listing examples/pressure_column/pressure_column.i
