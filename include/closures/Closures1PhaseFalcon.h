#pragma once

#include "ClosuresCompat.h"

class FlowChannel1Phase;

/**
 * Single-phase closures for tube geometry based on TRACE v5
 */
class Closures1PhaseFalcon : public FalconClosures1PhaseBase
{
public:
  Closures1PhaseFalcon(const InputParameters & params);

  virtual void checkFlowChannel(const ClosuresFlowChannel & flow_channel) const override;
  virtual void checkHeatTransfer(const ClosuresHeatTransfer & heat_transfer,
                                 const ClosuresFlowChannel & flow_channel) const override;
  virtual void addMooseObjectsFlowChannel(const ClosuresFlowChannel & flow_channel) override;
  virtual void addMooseObjectsHeatTransfer(const ClosuresHeatTransfer & heat_transfer,
                                           const ClosuresFlowChannel & flow_channel) override;

protected:
  /**
   * Adds material that computes wall friction factor using Churchill correlation
   *
   * @param[in] flow_channel   Flow channel component
   */
  void addWallFrictionChurchillMaterial(const FlowChannel1Phase & flow_channel) const;

public:
  static InputParameters validParams();
};
