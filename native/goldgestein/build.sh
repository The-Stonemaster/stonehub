#!/bin/sh
# Erdphysik von Goldgestein.
#   sh build.sh        baut game/bin/libgoldgestein.linux.x86_64.so und merkt sich die Prüfsumme der Quellen
#   sh build.sh test   prüft Mengen, Gold und Werkzeuge ohne Godot
#   sh build.sh summe  zeigt die Prüfsumme der Quellen (test_goldgestein vergleicht sie mit der gemerkten)
# Die Bibliothek erwartet:
#   GCPP        Quellen von godot-cpp 4.5
#   GCPP_BUILD  deren Build:  cmake -S $GCPP -B $GCPP_BUILD -DGODOTCPP_TARGET=template_release -DGODOTCPP_BUILD_PROFILE=$PWD/profile.json
#   CXX         z. B. zig c++ -target x86_64-linux-gnu.2.28 (ältere glibc, damit sie überall lädt)
set -e
cd "$(dirname "$0")"; OUT=../../game/bin
summe() { cat basis.hpp erde.hpp korn.hpp werkzeug.hpp bagger.hpp bind.cpp | sha256sum | cut -d ' ' -f 1; }
OPT="-O3 -std=c++17 -fno-exceptions -ffast-math -fno-finite-math-only"
case "${1:-}" in
	test) T="$(mktemp -d)"; ${CXX_TEST:-g++} $OPT -march=x86-64-v3 test/test_erde.cpp -o "$T/test_erde"; for i in 0 1 2 3 4; do "$T/test_erde" $i > "$T/$i.txt" & P="${P:-} $!"; done; R=0; for p in $P; do wait $p || R=1; done; cat "$T"/?.txt; rm -r "$T"; exit $R ;;
	summe) summe; exit ;;
esac
mkdir -p $OUT
$CXX $OPT -mcpu=x86_64_v3 -fPIC -shared -Wl,-z,nodelete -fvisibility=hidden -DLINUX_ENABLED -DUNIX_ENABLED -DTHREADS_ENABLED \
	-I"$GCPP/include" -I"$GCPP/gdextension" -I"$GCPP_BUILD/gen/include" bind.cpp "$GCPP_BUILD/bin/libgodot-cpp.linux.template_release.x86_64.a" -s -o $OUT/libgoldgestein.linux.x86_64.so
summe > $OUT/libgoldgestein.quelle.txt
