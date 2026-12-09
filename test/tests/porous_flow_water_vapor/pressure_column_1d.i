# NOTES:
# Working pressure-column model (2026-10-29):
#  - 1 m x 300 m column, 1 x 120 cells, gravity on, hydrostatic start (3.0 MPa top, 5.45 MPa bottom)
#  - bottom: Dirichlet p = 5.45 MPa and h = h(500 K, 5.45 MPa), so water can flow in
#  - top: outside pressure ramped 3 --> 0.5 MPa over 1e6 s, then held; 5 days in this test (1 year in the full model)
#  - vent top (default): water and its heat leave through the top via 
#    PorousFlowPiecewiseLinearSink per phase
#    (fixed-top alternative: BCs/active='top_pressure top_enthalpy')
#  - line_search = l2 (bt stalls when a row of cells is about to dry out)
#  - PorousFlowWaterVaporConsistent, stock advection and conduction kernels
#  - Corey n=1 relperm, liquid s_res 0.3, vapor 0 (Solms)
#  - nl_abs_tol 1e-7 (the 1e-8 run stalled on a 1.07e-8 residual floor)


# =======================================
# Two-phase pressure-column model
#
#   Baseline inputs
#   ------------------------------
#   domain        1 m x 300 m, 1 x 120 cells
#   T_initial     500 K
#   p_top         3 --> 0.5 MPa over 1e6 s, then held
#   permeability  1e-12 m^2
#   porosity      0.10
#   fluid         H2O, liquid + vapor
#
#   Host primary variables
#     pliquid     liquid pore pressure
#     enthalpy    total H2O specific enthalpy
#
#   host temperature and phase saturations come from the 
#   P-h water-vapor state
# =======================================

[Mesh]
  [gen]
    type = GeneratedMeshGenerator
    dim = 2
    ymin = 0
    ymax = 300
    xmax = 1
    ny = 120
    nx = 1
    subdomain_ids = 0
    subdomain_name = host
  []
[]


[GlobalParams]
## for every Porousflow object, define in UserObjects
  PorousFlowDictator = dictator
## gravity in vertical direction only
  gravity = '0 -9.81 0'
[]


# PorousFlow model bookkeeping
# -------------------------------------------------------------
# host has 2 fluid phases and 1 fluid component
#
# phase 0     : liquid water
# phase 1     : water vapor
# component 0 : H2O
#
# primary variables are liquid pressure and enthalpy
# -------------------------------------------------------------
[UserObjects]
  [dictator]
    type = PorousFlowDictator
    porous_flow_vars = 'pliquid enthalpy'
    number_fluid_phases = 2
    number_fluid_components = 1
  []

  # zero capillary pressure
  #  - i.e. (pc = 0) sets liquid pressure equals steam pressure, 
  #    same as the HYDROTHERM and CSMP++ models
  [pc]
    type = PorousFlowCapillaryPressureConst
    pc = 0 
  []

  # water-steam equilibrium fluid state
  # -----------------------------------
  # implements a water–steam state calculation from EOS directly 
  # note: PF stock method allows wrong side of T_sat and gives liquid a steam density
  # stock method is in PorousFlowWaterVapor
  # -----------------------------------
  [water_vapor]
    type = PorousFlowWaterVaporConsistent # custom object/code
    consistent_temperature = true # uses h(p, T) = h, not from stock IF97’s backward T(p, h)
    saturated_absent_phase = true # absent phase gets saturated properties instead of 0 density
    water_fp = true_water
    capillary_pressure = pc 
  []
[]


[Variables]

  # host liquid pore pressure
  [pliquid]
    block = 'host'
  []

  # host H2O specific enthalpy
  [enthalpy]
    block = 'host'
  []
[]


[AuxVariables]
# -------------------------------------------------------------
# host thermodynamic fields derived from pliquid and enthalpy
#  notes: 
#  -there can be multiple pores per mesh cell
#  -setting family to LAGRANCE calculates nodal values, 
#  -settgin family to MONOMIAL calucaltes per cell values
# -------------------------------------------------------------


  # initial host temperature field used to construct enthalpy IC
  [geotherm_ic] #nodal
    order = FIRST
    family = LAGRANGE
    block = 'host'
  []

  [host_temperature] #per cell
    order = CONSTANT
    family = MONOMIAL
    block = 'host'
  []

  [liquid_saturation] #share of pore space
    order = CONSTANT
    family = MONOMIAL
    block = 'host'
  []

  [vapor_saturation] #share of pore space
    order = CONSTANT
    family = MONOMIAL
    block = 'host'
  []

  [vapor_pressure] 
    order = CONSTANT
    family = MONOMIAL
    block = 'host'
  []

  # liquid Darcy velocity
  [liquid_darcy_x]
    order = CONSTANT
    family = MONOMIAL
    block = 'host'
  []

  [liquid_darcy_y]
    order = CONSTANT
    family = MONOMIAL
    block = 'host'
  []

  [liquid_darcy_z]
    order = CONSTANT
    family = MONOMIAL
    block = 'host'
  []

  # vapor Darcy velocity
  [vapor_darcy_x]
    order = CONSTANT
    family = MONOMIAL
    block = 'host'
  []

  [vapor_darcy_y]
    order = CONSTANT
    family = MONOMIAL
    block = 'host'
  []

  [vapor_darcy_z]
    order = CONSTANT
    family = MONOMIAL
    block = 'host'
  []
  # outside pressure the vent top drains to (follows top_pressure_ramp)
  [p_ext]
    order = FIRST
    family = LAGRANGE
  []
[]


[AuxKernels]

  # host temperature from the P-h state, output only
  [host_temperature]
    type = PorousFlowPropertyAux
    variable = host_temperature
    property = temperature
    block = 'host'
    execute_on = 'initial timestep_end'
  []

  [liquid_saturation]
    type = MaterialStdVectorAux
    variable = liquid_saturation
    property = PorousFlow_saturation_nodal
    index = 0
    block = 'host'
    execute_on = 'initial timestep_end'
  []

  [vapor_saturation]
    type = MaterialStdVectorAux
    variable = vapor_saturation
    property = PorousFlow_saturation_nodal
    index = 1
    block = 'host'
    execute_on = 'initial timestep_end'
  []

  [vapor_pressure]
    type = PorousFlowPropertyAux
    variable = vapor_pressure
    property = pressure
    phase = 1
    block = 'host'
    execute_on = 'initial timestep_end'
  []

  # liquid Darcy velocity components
  [liquid_darcy_x]
    type = PorousFlowDarcyVelocityComponent
    variable = liquid_darcy_x
    fluid_phase = 0
    component = x
    block = 'host'
    execute_on = 'initial timestep_end'
  []

  [liquid_darcy_y]
    type = PorousFlowDarcyVelocityComponent
    variable = liquid_darcy_y
    fluid_phase = 0
    component = y
    block = 'host'
    execute_on = 'initial timestep_end'
  []

  [liquid_darcy_z]
    type = PorousFlowDarcyVelocityComponent
    variable = liquid_darcy_z
    fluid_phase = 0
    component = z
    block = 'host'
    execute_on = 'initial timestep_end'
  []

  # vapor Darcy velocity components
  [vapor_darcy_x]
    type = PorousFlowDarcyVelocityComponent
    variable = vapor_darcy_x
    fluid_phase = 1
    component = x
    block = 'host'
    execute_on = 'initial timestep_end'
  []

  [vapor_darcy_y]
    type = PorousFlowDarcyVelocityComponent
    variable = vapor_darcy_y
    fluid_phase = 1
    component = y
    block = 'host'
    execute_on = 'initial timestep_end'
  []

  [vapor_darcy_z]
    type = PorousFlowDarcyVelocityComponent
    variable = vapor_darcy_z
    fluid_phase = 1
    component = z
    block = 'host'
    execute_on = 'initial timestep_end'
  []

  # evaluated at the start fo each step
  [p_ext_aux]
    type = FunctionAux
    variable = p_ext
    function = top_pressure_ramp
    execute_on = 'initial timestep_begin'
  []
[]


[Functions]

  # hydrostatic liquid pressure, rho = 831.66 kg/m^3 (IF97 at 500 K, 3 MPa)
  [hydrostatic_pressure]
    type = ParsedFunction
    expression = '3.0e6 + 831.66*9.81*(300-y)'
  []

  # uniform initial temperature
  [geothermal_temperature]
    type = ParsedFunction
    expression = '500'
  []

  # outside pressure 3 -> 0.5 MPa over 1e6 s, then held
  # psat(500 K) = 2.64 MPa
  [top_pressure_ramp]
    type = PiecewiseLinear
    x = '0 1e6 3e6'
    y = '3.0e6 0.5e6 0.5e6'
  []

[]


## governing equations
## --------------------------------------------------
## phase Darcy volumetric flux
##   q_i = -(k k_r,i / mu_i) (grad P_i - rho_i g)
##
## total H2O mass balance
##   d/dt [phi (S_l rho_l + S_v rho_v)]
##   + div(rho_l q_l + rho_v q_v) = 0
##
## energy balance
##   d/dt [(1-phi) rho_r c_r T
##         + phi(S_l rho_l e_l + S_v rho_v e_v)]
##   + div(rho_l h_l q_l + rho_v h_v q_v
##         - lambda_eff grad T) = 0
##
## saturation closure
##   S_l + S_v = 1
## --------------------------------------------------
[Kernels]

  # total H2O mass storage
  [host_mass_storage]
    type = PorousFlowMassTimeDerivative
    variable = pliquid
    fluid_component = 0
    block = 'host'
  []

  # liquid + vapor advective H2O mass flux
  [host_mass_advection]
    type = PorousFlowAdvectiveFlux
    variable = pliquid
    fluid_component = 0
    block = 'host'
  []

  # host rock + fluid energy storage
  [host_energy_storage]
    type = PorousFlowEnergyTimeDerivative
    variable = enthalpy
    block = 'host'
  []

  # liquid + vapor advective heat transport
  [host_heat_advection]
    type = PorousFlowHeatAdvection
    variable = enthalpy
    block = 'host'
  []

  # conductive heat transport using T(P,h)
  [host_heat_conduction]
    type = PorousFlowHeatConduction
    variable = enthalpy
    block = 'host'
  []
[]


[ICs]

  # host hydrostatic pressure
  [pressure]
    type = FunctionIC
    variable = pliquid
    function = hydrostatic_pressure
    block = 'host'
  []

  # 500 K used to set the starting enthalpy
  [geotherm]
    type = FunctionIC
    variable = geotherm_ic
    function = geothermal_temperature
    block = 'host'
  []

  # starting enthalpy from P and T with IF97
  [host_enthalpy]
    type = PorousFlowFluidPropertyIC
    variable = enthalpy
    porepressure = pliquid
    temperature = geotherm_ic
    property = enthalpy
    temperature_unit = Kelvin
    fp = true_water
    block = 'host'
  []
[]


[BCs]
  # vent top (default): each phase leaves or enters the top at
  #   rate = (density k_nn k_r / viscosity) * (p_phase - p_ext) / (1 m)
  #   and carries its own enthalpy, top state is free
  # fixed top: BCs/active='top_pressure top_enthalpy bottom_p bottom_h'
  active = 'sink_mass_l sink_mass_v sink_heat_l sink_heat_v bottom_p bottom_h'
  [sink_mass_l]
    type = PorousFlowPiecewiseLinearSink
    variable = pliquid
    boundary = 'top'
    fluid_phase = 0
    PT_shift = p_ext
    pt_vals = '-1e9 1e9'
    multipliers = '-1e9 1e9'
    use_mobility = true
    use_relperm = true
    use_enthalpy = false
  []
  [sink_mass_v]
    type = PorousFlowPiecewiseLinearSink
    variable = pliquid
    boundary = 'top'
    fluid_phase = 1
    PT_shift = p_ext
    pt_vals = '-1e9 1e9'
    multipliers = '-1e9 1e9'
    use_mobility = true
    use_relperm = true
    use_enthalpy = false
  []
  [sink_heat_l]
    type = PorousFlowPiecewiseLinearSink
    variable = enthalpy
    boundary = 'top'
    fluid_phase = 0
    PT_shift = p_ext
    pt_vals = '-1e9 1e9'
    multipliers = '-1e9 1e9'
    use_mobility = true
    use_relperm = true
    use_enthalpy = true
  []
  [sink_heat_v]
    type = PorousFlowPiecewiseLinearSink
    variable = enthalpy
    boundary = 'top'
    fluid_phase = 1
    PT_shift = p_ext
    pt_vals = '-1e9 1e9'
    multipliers = '-1e9 1e9'
    use_mobility = true
    use_relperm = true
    use_enthalpy = true
  []


  # fixed top: pressure follows the ramp
  [top_pressure]
    type = FunctionDirichletBC
    variable = pliquid
    boundary = 'top'
    function = top_pressure_ramp
  []

  # fixed top: enthalpy held at h(500 K, 3 MPa) = 975.542239 kJ/kg (IF97)
  [top_enthalpy]
    type = DirichletBC
    variable = enthalpy
    boundary = 'top'
    value = 9.75542239e5
  []

  # bottom: Dirichlet p = 3.0e6 + 831.66*9.81*300 = 5.44757538 MPa (initial value), water can flow in
  [bottom_p]
    type = DirichletBC
    variable = pliquid
    boundary = 'bottom'
    value = 5447575.38
  []

  # bottom: Dirichlet h = h(500 K, 5.44757538 MPa) = 976.090704 kJ/kg (IF97)
  [bottom_h]
    type = DirichletBC
    variable = enthalpy
    boundary = 'bottom'
    value = 9.76090704e5
  []

  # no flux on sides

[]


[FluidProperties]

  # IF97 water properties
  [true_water]
    type = Water97FluidProperties
  []
[]


[Materials]

  # -----------------------------------------------------------
  # host water-vapor fluid state
  # qp properties are needed for Darcy gradients and conduction
  # nodal properties are needed for upwind fluxes and time derivatives
  # -----------------------------------------------------------

  [water_vapor_qp]
    type = PorousFlowFluidStateSingleComponent
    porepressure = pliquid
    enthalpy = enthalpy
    temperature_unit = Kelvin
    capillary_pressure = pc
    fluid_state = water_vapor
    at_nodes = false
    block = 'host'
  []

  [water_vapor_nodal]
    type = PorousFlowFluidStateSingleComponent
    porepressure = pliquid
    enthalpy = enthalpy
    temperature_unit = Kelvin
    capillary_pressure = pc
    fluid_state = water_vapor
    at_nodes = true
    block = 'host'
  []

  # host porosity at qps and nodes
  [porosity_qp]
    type = PorousFlowPorosityConst
    porosity = 0.1
    at_nodes = false
    block = 'host'
  []

  [porosity_nodal]
    type = PorousFlowPorosityConst
    porosity = 0.1
    at_nodes = true
    block = 'host'
  []

  # isotropic host intrinsic permeability
  [permeability]
    type = PorousFlowPermeabilityConst
    permeability = '1e-12 0 0   0 1e-12 0   0 0 1e-12'
    block = 'host'
  []

  # liquid relative permeability
  [relperm_liquid_qp]
    type = PorousFlowRelativePermeabilityCorey
    phase = 0
    n = 1
    s_res = 0.3
    sum_s_res = 0.3
    at_nodes = false
    block = 'host'
  []

  [relperm_liquid_nodal]
    type = PorousFlowRelativePermeabilityCorey
    phase = 0
    n = 1
    s_res = 0.3
    sum_s_res = 0.3
    at_nodes = true
    block = 'host'
  []

  # vapor relative permeability
  [relperm_vapor_qp]
    type = PorousFlowRelativePermeabilityCorey
    phase = 1
    n = 1
    s_res = 0
    sum_s_res = 0.3
    at_nodes = false
    block = 'host'
  []

  [relperm_vapor_nodal]
    type = PorousFlowRelativePermeabilityCorey
    phase = 1
    n = 1
    s_res = 0
    sum_s_res = 0.3
    at_nodes = true
    block = 'host'
  []

  # host rock volumetric internal energy
  # rho_r = 2500 kg m^-3
  # c_p,r = 1200 J kg^-1 K^-1
  [rock_internal_energy]
    type = PorousFlowMatrixInternalEnergy
    density = 2500.0
    specific_heat_capacity = 1200.0
    block = 'host'
  []

  # effective host thermal conductivity
  [thermal_conductivity]
    type = PorousFlowThermalConductivityIdeal
    dry_thermal_conductivity = '2.5 0 0  0 2.5 0  0 0 2.5'
    block = 'host'
  []
[]


# ----------------------------
# numerical solver
# ----------------------------
[Preconditioning]
  active = mumps

  [mumps]
    type = SMP
    full = true
    petsc_options_iname = '-pc_type -pc_factor_mat_solver_package'
    petsc_options_value = ' lu       mumps'
  []
[]


[Executioner]
  type = Transient
  solve_type = NEWTON

  # 5 days
  end_time = 432000

  nl_max_its = 50
  l_max_its = 100
  nl_abs_tol = 1e-7

  # dt doubles up to 1e5 as in the 1-year model, then 5e4, on a fixed schedule so the results do
  # not depend on iteration counts
  [TimeStepper]
    type = TimeSequenceStepper
    time_sequence = '1000 3000 7000 15000 31000 63000 127000 227000 327000 377000 427000 432000'
  []

  line_search = 'l2'
  automatic_scaling = true
  off_diagonals_in_auto_scaling = true
  compute_scaling_once = false
[]


# ----------------------------
# diagnostics
# ----------------------------
[Postprocessors]

  [max_pressure]
    type = NodalExtremeValue
    variable = pliquid
    value_type = max
    block = 'host'
    execute_on = 'initial timestep_end'
  []

  [min_pressure]
    type = NodalExtremeValue
    variable = pliquid
    value_type = min
    block = 'host'
    execute_on = 'initial timestep_end'
  []

  [max_host_temperature]
    type = ElementExtremeValue
    variable = host_temperature
    value_type = max
    block = 'host'
    execute_on = 'initial timestep_end'
  []

  [min_host_temperature]
    type = ElementExtremeValue
    variable = host_temperature
    value_type = min
    block = 'host'
    execute_on = 'initial timestep_end'
  []



  [max_vapor_saturation]
    type = ElementExtremeValue
    variable = vapor_saturation
    value_type = max
    block = 'host'
    execute_on = 'initial timestep_end'
  []

  [min_liquid_saturation]
    type = ElementExtremeValue
    variable = liquid_saturation
    value_type = min
    block = 'host'
    execute_on = 'initial timestep_end'
  []

  [liquid_mass]
    type = PorousFlowFluidMass
    phase = 0
    block = 'host'
    execute_on = 'initial timestep_end'
  []

  [vapor_mass]
    type = PorousFlowFluidMass
    phase = 1
    block = 'host'
    execute_on = 'initial timestep_end'
  []



[]

[Outputs]
  print_linear_residuals = false
  perf_graph = false
  csv = true
[]
