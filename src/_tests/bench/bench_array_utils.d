module _tests.bench.bench_array_utils;

import common;
import _tests.bench.bench;

void benchUtils() {
    writefln("================================================================");
    writefln(" Benchmarking Utils");
    writefln("================================================================");

    benchContains();
}
//──────────────────────────────────────────────────────────────────────────────────────────────────
private:

void benchContains() {

    Mt19937 rng;
    rng.seed(unpredictableSeed());

    byte[] createArray(int size) {
        byte[] arr = new byte[size];
        for(auto i=0; i<size; i++) {
            arr[i] = uniform(1, 255, rng).as!byte;
        }
        arr[$-1] = 0;
        return arr;
    }

    bool contains2(byte[] values, byte value) {
        foreach(v; values) if(v==value) return true;
        return false;
    }

    byte[] array = createArray(1024*1024);
    ulong value;

    if(array.indexOf(0) != array.length-1) throw new Error("Unexpected result");

    auto results = benchmark!({
        value += contains2(array, 5);
    })(1_000_000);

    writefln("contains took %s ms", results[0].total!"nsecs"/1000000.0);
    writefln("Value = %s", value);
}
