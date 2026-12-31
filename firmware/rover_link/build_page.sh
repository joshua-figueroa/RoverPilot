#!/bin/sh
# Builds page.h, which the ESP32 code includes, from page.html and rover_model.js.
set -e
cd "$(dirname "$0")"
{
  echo '// Generated from page.html by build_page.sh. Do not edit.'
  echo '#pragma once'
  printf 'const char PAGE[] = R"HTML('
  # One file, so the rover only has to answer once.
  awk '/^<script src="rover_model.js">/ {
    print "<script>"
    while ((getline line < "rover_model.js") > 0) print line
    print "</script>"
    next
  } { print }' page.html
  echo ')HTML";'
} > page.h
