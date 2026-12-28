#!/bin/sh
# Builds page.h, which the ESP32 code includes, from page.html.
set -e
cd "$(dirname "$0")"
{
  echo '// Generated from page.html by build_page.sh. Do not edit.'
  echo '#pragma once'
  printf 'const char PAGE[] = R"HTML('
  cat page.html
  echo ')HTML";'
} > page.h
