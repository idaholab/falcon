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

#pragma once

#include "PorousFlowWaterVapor.h"

/**
 * PorousFlowWaterVapor with two independent corrections near the saturation boundaries
 * hl(p) and hv(p). Pressures outside the two-phase range (p < p_triple or p > p_critical)
 * are handled exactly as in PorousFlowWaterVapor.
 *
 * 1. consistent_temperature: in the single-phase states, T is the root of the forward
 *    IAPWS-IF97 equation h(p, T) = h, kept on the correct side of Tsat(p), instead of the
 *    IF97 backward equation T(p, h). The backward equation only agrees with the forward one
 *    to ~25 mK, so just below hl (or just above hv) it can return T on the wrong side of
 *    Tsat. The forward property calls then switch IF97 region: the liquid phase is given
 *    steam density and internal energy, or the gas phase liquid ones.
 *
 * 2. saturated_absent_phase: the phase that is absent in a single-phase state is given the
 *    properties of the saturated phase at the same pressure, instead of zero density and
 *    enthalpy, so that they are continuous with the two-phase state at hl and hv. The absent
 *    phase still has zero saturation. Its density enters the gravity term of its Darcy flux
 *    at the quadpoints: with zero density, the flux of liquid next to a quadpoint in the gas
 *    state (or of gas next to a quadpoint in the liquid state) changes discontinuously when
 *    that quadpoint crosses hv (or hl).
 *
 * With consistent_temperature = true, single-phase temperatures outside the range of the water
 * properties (273.15 K to 2273.15 K, reached only by Newton trial points far from the solution)
 * are clamped to that range instead of throwing, so the residual stays finite and the line
 * search can back off.
 *
 * With consistent_temperature = false and saturated_absent_phase = false this object is
 * identical to PorousFlowWaterVapor.
 */
class PorousFlowWaterVaporConsistent : public PorousFlowWaterVapor
{
public:
  static InputParameters validParams();

  PorousFlowWaterVaporConsistent(const InputParameters & parameters);

  using PorousFlowWaterVapor::thermophysicalProperties;

  void thermophysicalProperties(const ADReal & pressure,
                                const ADReal & enthalpy,
                                unsigned int qp,
                                std::vector<FluidStateProperties> & fsp) const override;

protected:
  /**
   * Single-phase temperature at (pressure, enthalpy), restricted to [T_lo, T_hi].
   * Uses the forward-consistent root if consistent_temperature = true, otherwise the
   * IF97 backward equation
   */
  ADReal singlePhaseTemperature(const ADReal & pressure,
                                const ADReal & enthalpy,
                                Real T_lo,
                                Real T_hi) const;

  /// Use the forward-consistent single-phase temperature
  const bool _consistent_temperature;
  /// Give the absent phase saturated properties
  const bool _saturated_absent_phase;
  /// Lower temperature bound of the water properties (K)
  const Real _T_min;
  /// Upper temperature bound of the water properties (K)
  const Real _T_max;
  /// Upper temperature bound of the IF97 backward equations T(p, h) (K)
  const Real _T_max_backward;
};
