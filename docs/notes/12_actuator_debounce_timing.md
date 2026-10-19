# Vehicle Actuator Debounce & RGB Brake Driver
**Author:** sajan kumar (sajan.kumar@iitg.ac.in)
**Course:** CS322 / EE330 Advanced Computer Architecture, IIT Guwahati

## Overview
- Tri-color RGB LED (LD16): RED indicates AEB active, AMBER indicates YIELD/Caution, GREEN indicates Cruise.
- Slide switch inputs (SW[15:0]) filtered with 10 ms digital hysteresis debounce counter.
