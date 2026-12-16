#!/bin/bash
# Build j3y17lte-gapps-helper.zip from zip/ (unsigned: TWRP doesn't check zip signatures by default)
cd "$(dirname "$0")/zip" && rm -f ../j3y17lte-gapps-helper.zip && chmod 755 META-INF/com/google/android/update-binary && zip -q -r -X ../j3y17lte-gapps-helper.zip META-INF && echo "built $(cd .. && pwd)/j3y17lte-gapps-helper.zip"
