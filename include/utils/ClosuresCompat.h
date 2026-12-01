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

#include "ClosuresBase.h"
#include "Closures1PhaseBase.h"
#include "FlowChannelBase.h"
#include "HeatTransferBase.h"
#include "THMProblem.h"

/**
 * Compatibility layer that lets Falcon closures build against both moose versions:
 *  - older THM, where ClosuresBase takes FlowChannelBase/HeatTransferBase and has a THMProblem
 *    member '_sim'
 *  - newer THM, where ClosuresBase takes FlowChannelClosuresInterface/HeatTransferClosuresInterface
 *    and has a FEProblemBase member '_problem'
 *
 * Once all supported moose versions have the interfaces, this file can be removed.
 */
#if __has_include("FlowChannelClosuresInterface.h")
#define FALCON_THM_CLOSURES_INTERFACES 1
#else
#define FALCON_THM_CLOSURES_INTERFACES 0
#endif

#if FALCON_THM_CLOSURES_INTERFACES

#include "FlowChannelClosuresInterface.h"
#include "HeatTransferClosuresInterface.h"

/// Type that ClosuresBase uses to refer to a flow channel
using ClosuresFlowChannel = FlowChannelClosuresInterface;
/// Type that ClosuresBase uses to refer to a heat transfer connection
using ClosuresHeatTransfer = HeatTransferClosuresInterface;

namespace FalconClosuresCompat
{
/// Gets the THMProblem from a problem, as the newer ClosuresBase only provides a FEProblemBase
inline THMProblem &
getTHMProblem(FEProblemBase & problem)
{
  auto thm_problem = dynamic_cast<THMProblem *>(&problem);
  if (!thm_problem)
    ::mooseError("Falcon closures require the problem to be a THMProblem.");
  return *thm_problem;
}
}

/**
 * Adds the THMProblem member '_sim' to a closures base class, which the newer ClosuresBase no
 * longer has
 */
template <class T>
class FalconClosuresSim : public T
{
public:
  FalconClosuresSim(const InputParameters & params)
    : T(params), _sim(FalconClosuresCompat::getTHMProblem(this->_problem))
  {
  }

protected:
  /// Simulation
  THMProblem & _sim;
};

using FalconClosuresBase = FalconClosuresSim<ClosuresBase>;
using FalconClosures1PhaseBase = FalconClosuresSim<Closures1PhaseBase>;

#else

using ClosuresFlowChannel = FlowChannelBase;
using ClosuresHeatTransfer = HeatTransferBase;
using FalconClosuresBase = ClosuresBase;
using FalconClosures1PhaseBase = Closures1PhaseBase;

#endif

namespace FalconClosuresCompat
{
/**
 * Gets the flow channel component from the type that ClosuresBase passes
 */
inline const FlowChannelBase &
getFlowChannel(const ClosuresFlowChannel & flow_channel)
{
  const auto * fc = dynamic_cast<const FlowChannelBase *>(&flow_channel);
  if (!fc)
    ::mooseError("Falcon closures require the flow channel to be a FlowChannelBase component.");
  return *fc;
}

/**
 * Gets the heat transfer component from the type that ClosuresBase passes
 */
inline const HeatTransferBase &
getHeatTransfer(const ClosuresHeatTransfer & heat_transfer)
{
  const auto * ht = dynamic_cast<const HeatTransferBase *>(&heat_transfer);
  if (!ht)
    ::mooseError("Falcon closures require the heat transfer to be a HeatTransferBase component.");
  return *ht;
}
}
