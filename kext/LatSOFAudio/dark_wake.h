// T14 Gen 4 patch: background ("dark") wakes.
//
// macOS tells kernel clients kIOMessageSystemWillSleep only when the sleep comes from a full wake: XNU's
// IOPMrootDomain::handleOurPowerChangeStart takes kSystemMessageClientKernel out of the mask unless the system "has gained
// graphics capability since the last system wake". So after a dark wake (calendar, maintenance, charger: a few seconds,
// a dozen times a night) the DSP was built again on the power-up, and nobody powered it down for the sleep that followed:
// all four HDA power domains on until morning, 0 s of SLP_S0.
//
// Now nothing is built in a dark wake. Every power-up counts as one until macOS says otherwise: kernel clients get
// kIOMessageSystemWillPowerOn / HasPoweredOn exactly on the way to a full wake (willEnterFullWake). Two ways out if that
// message should ever be missed: somebody starts to record, or the machine has been up for two minutes.
#pragma once

struct LatDarkWake {
    volatile bool dark;                     // written by PM's thread (messages) and by the workloop
    unsigned      ticks;                    // workloop only
    static const unsigned kMaxTicks = 240;  // of 500 ms

    void slept()    { ticks = 0; dark = true; }
    void fullWake() { dark = false; }
    // jackPoll, once per tick while the machine is up: true = leave the hardware alone
    bool hold() {
        if (!dark) return false;
        if (++ticks >= kMaxTicks) { dark = false; return false; }
        return true;
    }
};
