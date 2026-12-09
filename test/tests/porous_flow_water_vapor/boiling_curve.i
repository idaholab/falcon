# Properties from PorousFlowWaterVaporConsistent along a line of enthalpy at fixed pressure,
# across the boiling curve (the saturated-liquid enthalpy hl or the saturated-vapor
# enthalpy hv). There is no solve: the fluid state is evaluated at the initial condition,
# and the element-averaged temperature, phase densities and gas saturation are written out.
#
# The default line, 1.4905e6 to 1.4915e6 J/kg at 12 MPa, crosses hl = 1.49133e6 J/kg. There,
# the IAPWS-IF97 backward equation T(p, h) used by PorousFlowWaterVapor returns a temperature
# above Tsat for liquid enthalpies up to about 120 J/kg below hl, so that the liquid is given
# the density of steam (70 kg/m^3 instead of 655 kg/m^3).

[Mesh]
  [gen]
    type = GeneratedMeshGenerator
    dim = 1
    nx = 200
  []
[]

[GlobalParams]
  PorousFlowDictator = dictator
[]

[Problem]
  solve = false
  kernel_coverage_check = false
[]

[UserObjects]
  [dictator]
    type = PorousFlowDictator
    porous_flow_vars = 'pliquid h'
    number_fluid_phases = 2
    number_fluid_components = 1
  []
  [pc]
    type = PorousFlowCapillaryPressureConst
    pc = 0
  []
  [water_vapor]
    type = PorousFlowWaterVaporConsistent
    water_fp = water
    capillary_pressure = pc
  []
[]

[FluidProperties]
  [water]
    type = Water97FluidProperties
  []
[]

[Variables]
  [pliquid]
    initial_condition = 12e6
  []
  [h]
  []
[]

[Functions]
  # enthalpy rises linearly from h_start (x = 0) to h_end (x = 1)
  [h_line]
    type = ParsedFunction
    expression = 'h_start + (h_end - h_start) * x'
    symbol_names = 'h_start h_end'
    symbol_values = '1.4905e6 1.4915e6'
  []
[]

[ICs]
  [h]
    type = FunctionIC
    variable = h
    function = h_line
  []
[]

[AuxVariables]
  [enthalpy]
    order = CONSTANT
    family = MONOMIAL
  []
  [temperature]
    order = CONSTANT
    family = MONOMIAL
  []
  [density_liquid]
    order = CONSTANT
    family = MONOMIAL
  []
  [density_gas]
    order = CONSTANT
    family = MONOMIAL
  []
  [saturation_gas]
    order = CONSTANT
    family = MONOMIAL
  []
[]

[AuxKernels]
  [enthalpy]
    type = ParsedAux
    variable = enthalpy
    expression = 'h'
    coupled_variables = h
  []
  [temperature]
    type = PorousFlowPropertyAux
    variable = temperature
    property = temperature
  []
  [density_liquid]
    type = PorousFlowPropertyAux
    variable = density_liquid
    property = density
    phase = 0
  []
  [density_gas]
    type = PorousFlowPropertyAux
    variable = density_gas
    property = density
    phase = 1
  []
  [saturation_gas]
    type = PorousFlowPropertyAux
    variable = saturation_gas
    property = saturation
    phase = 1
  []
[]

[Materials]
  [fluid_state]
    type = PorousFlowFluidStateSingleComponent
    porepressure = pliquid
    enthalpy = h
    temperature_unit = Kelvin
    capillary_pressure = pc
    fluid_state = water_vapor
  []
[]

[VectorPostprocessors]
  [line]
    type = ElementValueSampler
    variable = 'enthalpy temperature density_liquid density_gas saturation_gas'
    sort_by = x
  []
[]

[Executioner]
  type = Steady
[]

[Outputs]
  csv = true
  execute_on = timestep_end
[]
