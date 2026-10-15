# Conv2D Spatial Filtering & Kernel Derivations
**Author:** sajan kumar (sajan.kumar@iitg.ac.in)
**Course:** CS322 / EE330 Advanced Computer Architecture, IIT Guwahati

## Overview
Hardware convolution kernel matrix configurations:
- **Sobel Horizontal (Gx):** `[[-1, 0, +1], [-2, 0, +2], [-1, 0, +1]]`
- **Sobel Vertical (Gy):** `[[-1, -2, -1], [0, 0, 0], [+1, +2, +1]]`
- **Gradient Magnitude:** Approximate L1 norm |Gx| + |Gy| with threshold comparison (default: 60).
