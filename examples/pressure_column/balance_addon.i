# mass and energy balance recorders for the pressure column
#
# run:    falcon-opt -i pressure_column.i balance_addon.i
#
# backward euler: each step must satisfy
#   M_n - M_(n-1) = dt_n * (B_n - F_n)
#   E_n - E_(n-1) = dt_n * (BH_n - Q_n)
# F, Q   = outflow rates through the top (residuals of the top sinks)
# B, BH  = inflow rates through the bottom (kernel residuals at the Dirichlet nodes)
# rates are per metre out of plane (2D)

[AuxVariables]
  # residual of each top sink, saved at the nodes
  [out_mass_l]
  []
  [out_mass_v]
  []
  [out_heat_l]
  []
  [out_heat_v]
  []
  # residual of each kernel, saved at the nodes
  [res_mass_storage]
  []
  [res_mass_advection]
  []
  [res_energy_storage]
  []
  [res_heat_advection]
  []
  [res_heat_conduction]
  []
[]

[BCs]
  [sink_mass_l]
    save_in = out_mass_l
  []
  [sink_mass_v]
    save_in = out_mass_v
  []
  [sink_heat_l]
    save_in = out_heat_l
  []
  [sink_heat_v]
    save_in = out_heat_v
  []
[]

[Kernels]
  [host_mass_storage]
    save_in = res_mass_storage
  []
  [host_mass_advection]
    save_in = res_mass_advection
  []
  [host_energy_storage]
    save_in = res_energy_storage
  []
  [host_heat_advection]
    save_in = res_heat_advection
  []
  [host_heat_conduction]
    save_in = res_heat_conduction
  []
[]

[Postprocessors]
  # outflow rates through the top, kg/s and W per metre, positive = out
  [mass_out_l]
    type = NodalSum
    variable = out_mass_l
    boundary = top
    execute_on = 'initial timestep_end'
  []
  [mass_out_v]
    type = NodalSum
    variable = out_mass_v
    boundary = top
    execute_on = 'initial timestep_end'
  []
  [heat_out_l]
    type = NodalSum
    variable = out_heat_l
    boundary = top
    execute_on = 'initial timestep_end'
  []
  [heat_out_v]
    type = NodalSum
    variable = out_heat_v
    boundary = top
    execute_on = 'initial timestep_end'
  []

  # kernel residuals at the bottom nodes, their sum = inflow rate through the bottom, positive = in
  [bot_mass_storage]
    type = NodalSum
    variable = res_mass_storage
    boundary = bottom
    execute_on = 'initial timestep_end'
  []
  [bot_mass_advection]
    type = NodalSum
    variable = res_mass_advection
    boundary = bottom
    execute_on = 'initial timestep_end'
  []
  [bot_energy_storage]
    type = NodalSum
    variable = res_energy_storage
    boundary = bottom
    execute_on = 'initial timestep_end'
  []
  [bot_heat_advection]
    type = NodalSum
    variable = res_heat_advection
    boundary = bottom
    execute_on = 'initial timestep_end'
  []
  [bot_heat_conduction]
    type = NodalSum
    variable = res_heat_conduction
    boundary = bottom
    execute_on = 'initial timestep_end'
  []

  # rock + liquid + vapor energy (phase left empty would count the rock only)
  [total_energy]
    type = PorousFlowHeatEnergy
    phase = '0 1'
    execute_on = 'initial timestep_end'
  []
[]
