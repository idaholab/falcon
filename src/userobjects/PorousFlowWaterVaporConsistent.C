/****************************************************************/
/*             DO NOT MODIFY OR REMOVE THIS HEADER              */
/*          FALCON - Fracturing And Liquid CONvection           */
/*                                                              */
/*       (c)     2012 Battelle Energy Alliance, LLC             */
/*                   ALL RIGHTS RESERVED                        */
/*                                                              */
/*          Prepared by Battelle Energy Alliance, LLC           */
/*            Under Contract No. DE-AC07-05ID14517              */
/*            With the U. S. Department of Energy               */
/*                                                              */
/*            See COPYRIGHT for full restrictions               */
/****************************************************************/

#include "PorousFlowWaterVaporConsistent.h"
#include "SinglePhaseFluidProperties.h"

registerMooseObject("FalconApp", PorousFlowWaterVaporConsistent);

InputParameters
PorousFlowWaterVaporConsistent::validParams()
{
  InputParameters params = PorousFlowWaterVapor::validParams();
  params.addParam<bool>(
      "consistent_temperature",
      true,
      "Compute the single-phase temperature from the forward equation h(p, T) = h on the "
      "correct side of the saturation temperature, instead of the backward equation T(p, h)");
  params.addParam<bool>(
      "saturated_absent_phase",
      true,
      "Give the phase that is absent in a single-phase state the properties of the saturated "
      "phase at the same pressure, instead of zero density and enthalpy");
  params.addClassDescription("Fluid state class for water and vapor with a forward-consistent "
                             "single-phase temperature and saturated properties for the absent "
                             "phase");
  return params;
}

PorousFlowWaterVaporConsistent::PorousFlowWaterVaporConsistent(const InputParameters & parameters)
  : PorousFlowWaterVapor(parameters),
    _consistent_temperature(getParam<bool>("consistent_temperature")),
    _saturated_absent_phase(getParam<bool>("saturated_absent_phase")),
    _T_min(273.15),
    _T_max(2273.15),
    _T_max_backward(1073.15)
{
}

ADReal
PorousFlowWaterVaporConsistent::singlePhaseTemperature(const ADReal & pressure,
                                                       const ADReal & enthalpy,
                                                       Real T_lo,
                                                       Real T_hi) const
{
  if (!_consistent_temperature)
    return _water_fp.T_from_p_h(pressure, enthalpy);

  const Real p = pressure.value();
  const Real h = enthalpy.value();

  // Initial guess from the IF97 backward equation, which is only available between the lower
  // temperature bound and 1073.15 K
  const Real T_guess_hi = std::min(_T_max_backward, T_hi);
  Real T;
  if (h <= _water_fp.h_from_p_T(p, T_lo))
    T = T_lo;
  else if (h >= _water_fp.h_from_p_T(p, T_guess_hi))
    T = T_guess_hi;
  else
    T = _water_fp.T_from_p_h(p, h);

  // Newton iterations on the forward equation h(p, T) = h, kept inside [T_lo, T_hi] so that
  // the forward property calls never switch phase region
  Real h_T, dh_dp, dh_dT;
  bool converged = false;
  for (unsigned int it = 0; it < 50; ++it)
  {
    T = std::min(std::max(T, T_lo), T_hi);
    _water_fp.h_from_p_T(p, T, h_T, dh_dp, dh_dT);
    const Real T_new = std::min(std::max(T - (h_T - h) / dh_dT, T_lo), T_hi);

    if (std::abs(T_new - T) <= 1.0e-10 * T)
    {
      T = T_new;
      converged = true;
      break;
    }
    T = T_new;
  }

  if (!converged)
    mooseException(
        name(), ": single-phase temperature not converged at p = ", p, " Pa, h = ", h, " J/kg");

  // One more Newton step in AD arithmetic gives the implicit-function derivatives
  //   dT/dh = 1 / cp,  dT/dp = -(dh/dp)_T / cp
  _water_fp.h_from_p_T(p, T, h_T, dh_dp, dh_dT);
  ADReal T_ad = T + (enthalpy - _water_fp.h_from_p_T(pressure, ADReal(T))) / dh_dT;

  // States outside the range of the water properties (Newton trial points far from the
  // solution) are clamped to the temperature bounds instead of throwing, so that the residual
  // stays finite and the line search can back off
  if (T_ad.value() < T_lo)
    T_ad.value() = T_lo;
  else if (T_ad.value() > T_hi)
    T_ad.value() = T_hi;

  return T_ad;
}

void
PorousFlowWaterVaporConsistent::thermophysicalProperties(
    const ADReal & pressure,
    const ADReal & enthalpy,
    unsigned int qp,
    std::vector<FluidStateProperties> & fsp) const
{
  // Unchanged behaviour with both corrections off, or outside the two-phase pressure range
  if ((!_consistent_temperature && !_saturated_absent_phase) || pressure.value() < _p_triple ||
      pressure.value() > _p_critical)
  {
    // The stock T(p, h) aborts the run (mooseError) for IF97 region 5 (T > 1073.15 K). Newton
    // trial points can land there next to a hot intrusion, so fail the solve instead and let
    // the time step be cut
    if (pressure.value() > 0.0 && pressure.value() <= 50.0e6 &&
        enthalpy.value() > _water_fp.h_from_p_T(pressure.value(), _T_max_backward))
      mooseException(name(),
                     ": state in IF97 region 5 (T > 1073.15 K) at p = ",
                     pressure.value(),
                     " Pa, h = ",
                     enthalpy.value(),
                     " J/kg");

    PorousFlowWaterVapor::thermophysicalProperties(pressure, enthalpy, qp, fsp);
    return;
  }

  FluidStateProperties & liquid = fsp[_aqueous_phase_number];
  FluidStateProperties & gas = fsp[_gas_phase_number];

  // Saturation temperature, and enthalpies of saturated liquid and saturated vapor
  const ADReal Tsat = _water_fp.vaporTemperature(pressure);
  const ADReal Tsatl = Tsat - _dT;
  const ADReal Tsatv = Tsat + _dT;
  const ADReal hl = _water_fp.h_from_p_T(pressure, Tsatl);
  const ADReal hv = _water_fp.h_from_p_T(pressure, Tsatv);

  if (enthalpy.value() < hl.value())
  {
    // Liquid. Liquid properties are evaluated at T <= Tsat - dT, so they always come from
    // the liquid region
    const ADReal T = singlePhaseTemperature(pressure, enthalpy, _T_min, Tsatl.value());

    liquid.pressure = pressure;
    liquid.temperature = T;
    liquid.density = _water_fp.rho_from_p_T(pressure, T);
    liquid.viscosity = _water_fp.mu_from_p_T(pressure, T);
    liquid.enthalpy = enthalpy;
    liquid.internal_energy = _water_fp.e_from_p_T(pressure, T);
    liquid.saturation = 1.0;
    liquid.mass_fraction[_fluid_component] = 1.0;

    // Absent gas phase: saturated vapor properties, continuous with the two-phase state at hl
    if (_saturated_absent_phase)
    {
      gas.pressure = pressure + _pc.capillaryPressure(1.0, qp);
      gas.temperature = Tsat;
      gas.density = _water_fp.rho_from_p_T(pressure, Tsatv);
      gas.viscosity = _water_fp.mu_from_p_T(pressure, Tsatv);
      gas.enthalpy = hv;
      gas.internal_energy = _water_fp.e_from_p_T(pressure, Tsatv);
      gas.mass_fraction[_fluid_component] = 1.0;
    }
  }
  else if (enthalpy.value() <= hv.value())
  {
    // Two phase, as in PorousFlowWaterVapor
    const ADReal X = (enthalpy - hl) / (hv - hl);

    // Density of saturated liquid and saturated vapor
    const ADReal rhol = _water_fp.rho_from_p_T(pressure, Tsatl);
    const ADReal rhov = _water_fp.rho_from_p_T(pressure, Tsatv);

    // Vapor (gas) saturation
    const ADReal satv = X * rhol / (rhov + X * (rhol - rhov));

    gas.temperature = Tsat;
    gas.density = rhov;
    gas.viscosity = _water_fp.mu_from_p_T(pressure, Tsatv);
    gas.enthalpy = hv;
    gas.internal_energy = _water_fp.e_from_p_T(pressure, Tsatv);
    gas.saturation = satv;

    liquid.temperature = Tsat;
    liquid.density = rhol;
    liquid.viscosity = _water_fp.mu_from_p_T(pressure, Tsatl);
    liquid.enthalpy = hl;
    liquid.internal_energy = _water_fp.e_from_p_T(pressure, Tsatl);
    liquid.saturation = 1.0 - satv;

    liquid.pressure = pressure;
    gas.pressure = pressure + _pc.capillaryPressure(liquid.saturation, qp);

    gas.mass_fraction[_fluid_component] = 1.0;
    liquid.mass_fraction[_fluid_component] = 1.0;
  }
  else
  {
    // Gas. Gas properties are evaluated at T >= Tsat + dT (at the gas pressure), so they
    // always come from the vapor region
    gas.pressure = pressure + _pc.capillaryPressure(0.0, qp);

    Real Tsatv_gas = Tsatv.value();
    if (gas.pressure.value() != pressure.value() && gas.pressure.value() >= _p_triple &&
        gas.pressure.value() <= _p_critical)
      Tsatv_gas = _water_fp.vaporTemperature(gas.pressure.value()) + _dT;

    const ADReal T = singlePhaseTemperature(gas.pressure, enthalpy, Tsatv_gas, _T_max);

    gas.saturation = 1.0;
    gas.temperature = T;
    liquid.temperature = T;
    gas.density = _water_fp.rho_from_p_T(gas.pressure, T);
    gas.viscosity = _water_fp.mu_from_p_T(gas.pressure, T);
    gas.enthalpy = enthalpy;
    gas.internal_energy = _water_fp.e_from_p_T(gas.pressure, T);
    gas.mass_fraction[_fluid_component] = 1.0;

    // Absent liquid phase: saturated liquid properties, continuous with the two-phase state at
    // hv
    if (_saturated_absent_phase)
    {
      liquid.pressure = pressure;
      liquid.density = _water_fp.rho_from_p_T(pressure, Tsatl);
      liquid.viscosity = _water_fp.mu_from_p_T(pressure, Tsatl);
      liquid.enthalpy = hl;
      liquid.internal_energy = _water_fp.e_from_p_T(pressure, Tsatl);
      liquid.mass_fraction[_fluid_component] = 1.0;
    }
  }
}
