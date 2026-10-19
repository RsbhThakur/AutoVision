# Autonomous Emergency Braking (AEB) Latency Budget
**Author:** sajan kumar (sajan.kumar@iitg.ac.in)
**Course:** CS322 / EE330 Advanced Computer Architecture, IIT Guwahati

## Overview
Critical safety timing budget:
- Total reaction time must remain under one video frame period (< 16.6 ms).
- When obstacle detected with Ymax >= 55 and count >= 150, hardware trip signal is asserted in <= 2 clock cycles (40 ns).
