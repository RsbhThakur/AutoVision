# Edge-AI Geometric Sign Classifier Architecture
**Author:** sajan kumar (sajan.kumar@iitg.ac.in)
**Course:** CS322 / EE330 Advanced Computer Architecture, IIT Guwahati

## Overview
Extracts geometric spatial moments from real-time binary edge pixels:
- Real-time accumulator registers track Xmin, Xmax, Ymin, Ymax and total edge pixel count.
- Classifies signs: Octagon (STOP), Inverted Triangle (YIELD), Circle (SPEED LIMIT).
