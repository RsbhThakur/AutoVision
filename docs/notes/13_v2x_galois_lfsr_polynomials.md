# V2X Galois LFSR Cryptographic Stream Cipher
**Author:** sajan kumar (sajan.kumar@iitg.ac.in)
**Course:** CS322 / EE330 Advanced Computer Architecture, IIT Guwahati

## Overview
- 16-bit Galois Linear Feedback Shift Register using characteristic tap polynomial 0xD400 (x^16 + x^15 + x^13 + x^4 + 1).
- Generates pseudorandom keystream byte-by-byte for symmetric payload encryption and descrambling.
