module _tests.containers.test_hashmap;

import common;

import _tests.test;

void testHashmap() {
    writefln("[hashmap]");

    testInitialisation();
    testAdd();
    testGet();
    testRemove();
    testClear();
    testKeys();
    testValues();
    testKeysValues();
    testCompute();

    static if(true) {
        foreach(i; 0..5) {
            fuzzTest(i.as!uint, 10_000);
        }
    }
}

//══════════════════════════════════════════════════════════════════════════════════════════════════
private:

void testInitialisation() {
    writefln(" [Initialisation]");

    hashmap!(uint,uint) m;
    assert(m.length == 0);
    assert(m.capacity == 0);
    assert(m.isEmpty());
}

void testAdd() {
    writefln(" [Add]");

    {
        hashmap!(uint,uint) m;

        // Add new key value
        m[1] = 10;
        assert(!m.isEmpty());
        assert(m.length == 1);
        assert(m.capacity == 16);

        assert(m[1] == 10);

        // Update existing key value
        m[1] = 20;
        assert(!m.isEmpty());
        assert(m.length == 1);
        assert(m.capacity == 16);
        assert(m[1] == 20);
    }
    {
        hashmap!(string,uint) m;
        m["a"] = 1;
        assert(m["a"] == 1);
        assert(m["b"] == uint.init);
    }
}

void testGet() {
    writefln(" [Get]");

    {
        hashmap!(uint,uint) m;
        m[1] = 10;
        m[2] = 20;
        assert(m[2] == 20);
        assert(m[1] == 10);
        assert(m[3] == uint.init);
    }
    {
        hashmap!(string,uint) m;
        m["a"] = 1;
        assert(*m.getPtr("a") == 1);
        assert(m.getPtr("b") is null);
    }
}

void testRemove() {
    writefln(" [Remove]");

    hashmap!(uint,uint) m;
    m[1] = 10;
    m[2] = 20;

    assert(m.remove(1) == 10);
    assert(m.length == 1);
    assert(m[1] == uint.init);
    assert(m[2] == 20);

    assert(m.remove(3) == uint.init);
    assert(m.length == 1);

    assert(m.remove(2) == 20);
    assert(m.length == 0);
    assert(m.isEmpty());
}

void testClear() {
    writefln(" [Clear]");

    hashmap!(uint,uint) m;
    m[1] = 10;
    m[2] = 20;
    assert(m.length == 2);

    m.clear();
    assert(m.length == 0);
    assert(m.isEmpty());

    // The capacity is unchanged
    assert(m.capacity == 16);
}

void testKeys() {
    writefln(" [Keys]");

    hashmap!(uint,uint) m;
    m[1] = 10;
    m[2] = 20;
    auto keys = m.keys();
    assert(keys.length == 2);
    assert(keys[0] == 1 || keys[0] == 2);
    assert(keys[1] == 1 || keys[1] == 2);
    assert(keys[0] != keys[1]);
}

void testValues() {
    writefln(" [Values]");

    hashmap!(uint,uint) m;
    m[1] = 10;
    m[2] = 20;
    auto values = m.values();
    assert(values.length == 2);
    assert(values[0] == 10 || values[0] == 20);
    assert(values[1] == 10 || values[1] == 20);
    assert(values[0] != values[1]);
}

void testKeysValues() {
    writefln(" keys(), values(), byKey(), byValue(), byKeyValue()");
    hashmap!(uint,uint) m;
    m[19] = 80;
    m[11] = 60;
    m[3] = 40;
    m[7] = 50;
    m[15] = 70;
    m[0] = 90;
    assert(m.length == 6);

    uint[] keys = m.keys();
    keys.sort();
    assert(keys == [0,3,7,11,15,19]);

    // The keys array should be a copy
    uint[] keys2 = m.keys();
    assert(keys2.ptr != keys.ptr);

    uint[] values = m.values();
    values.sort();
    assert(values == [40,50,60,70,80,90]);

    // The values array should be a copy
    uint[] values2 = m.values();
    assert(values2.ptr != values.ptr);

    writefln("byKeyValue:");
    foreach(e; m.byKeyValue()) {
        writefln("%s = %s", e.key, e.value);
    }
    writefln("byKey:");
    foreach(e; m.byKey()) {
        writefln("%s", e);
    }
    writefln("byValue:");
    foreach(e; m.byValue()) {
        writefln("%s", e);
    }
}
void testCompute() {
    writefln(" [Compute]");

    {
        hashmap!(string,uint) m;
        m["1"] = 10;
        m["2"] = 20;

        bool delegate (string, uint*) createFunc = (string key, uint* value) {
            *value = key.to!uint * 10;
            return true;
        };

        bool delegate (string, uint*) updateFunc = (string key, uint* value) {
            *value += 5;
            return true;
        };

        assert(m.compute("3", createFunc, updateFunc) == 30);
        assert(m["3"] == 30);
        assert(m.compute("3", createFunc, updateFunc) == 35);
        assert(m["3"] == 35);
    }
    {
        hashmap!(uint,uint) m;

        m[19] = 80;
        assert(m.length()==1);

        // Key is in the map. Call updateFunc and set v = 3 and return true to update the value
        m.compute(19, (k,v) { assert(false); return false;}, (k,v) { *v = 3; return true; });
        assert(m[19] == 3);
        assert(m.length()==1);

        // Key is in the map. Call updateFunc and set v = 4 and return false to remove the key
        m.compute(19, (k,v) { assert(false); return false; }, (k,v) { *v = 4; return false; });
        assert(!m.containsKey(19));
        assert(m.length()==0);

        // Key is not in the map. Call insertFunc, set v = 4 and return true to insert the key,value
        m.compute(11, (k,v) { *v = 4; return true; }, (k,v) { assert(false); return false; });
        assert(m[11] == 4);
        assert(m.length()==1);

        // Key is not in the map. Call insertFunc, set v = 5 and return false to not insert the key,value
        m.compute(12, (k,v) { *v = 5; return false; }, (k,v) { assert(false); return false; });
        assert(!m.containsKey(12));
        assert(m[11] == 4);
        assert(m.length()==1);
    }
}

void fuzzTest(uint iteration, uint numActions) {
    writefln("----------------------------------------------------------------");
    writefln(" [%s] Fuzz Testing hashmap (%s actions)", iteration+1, numActions);
    writefln("----------------------------------------------------------------");

    Mt19937 rng;
    auto seed = unpredictableSeed();
    //seed = 3413898126;
    rng.seed(seed);
    writefln("seed = %s", seed);

    hashmap!(ulong,ulong) um;
    ulong[ulong] dmap;

    void dumpMaps() {
        import std.algorithm : sort;
        writefln("----------------------------------------------------------------");
        writefln("Dumping UnorderedMap (size = %s)", um.length());
        writefln("----------------------------------------------------------------");
        auto sortedKeys = um.keys().sort();
        foreach(k; sortedKeys) {
            writefln("%s = %s", k, um[k]);
        }
        writefln("----------------------------------------------------------------");
        writefln("Dumping dmap (length = %s)", dmap.length);
        writefln("----------------------------------------------------------------");
        sortedKeys = dmap.keys.sort();
        foreach(k; sortedKeys) {
            writefln("%s = %s", k, dmap[k]);
        }
    }

    ulong[] keys;

    ulong getKey() {
        if(keys.length == 0) return 0;
        if(keys.length == 1) return keys[0];
        return keys[uniform(0, keys.length, rng)];
    }

    ulong numInserts = 0;
    ulong numUpdates = 0;
    ulong numRemoves = 0;

    try{
        foreach(i; 0..numActions) {

            // Collect garbage every 1000 actions to see if any of our values disappear
            if((i % 1000) == 0) {
                GC.collect();
            }

            auto r = uniform01(rng);

            if(r < 0.7) {
                // Add a new key
                ulong key = uniform(1L, 1_000_000_000L, rng);
                keys ~= key;
                //writefln("Adding %s = %s", key, i);

                um[key]   = i+1;
                dmap[key] = i+1;
                numInserts++;
            } else if(keys.length > 0 && r < 0.85) {
                // Update a key
                ulong key = getKey();
                //writefln("Updating %s = %s", key, i);

                um[key]   = i+1;
                dmap[key] = i+1;
                numUpdates++;
            } else {
                // Remove a key
                ulong key = getKey();
                //writefln("Removing %s", key);

                bool a = um.remove(key) != 0;
                bool b = dmap.remove(key);
                numRemoves++;
                assert(a == b, "remove %s failed, a = %s, b = %s".format(key, a, b));
            }
            // Check size
            assert(um.length()==dmap.length);
            // Check key, values
            foreach(k; um.keys()) {
                assert(um[k] == dmap[k]);
            }
            foreach(k; dmap.keys()) {
                assert(um[k] == dmap[k]);
            }
        }
    }catch(Exception e) {
        writefln("Failed: %s", e);
        dumpMaps();
        throw e;
    }
    writefln(" Passed: %s keys, %s inserts, %s updates, %s removes", um.length(), numInserts, numUpdates, numRemoves);
    //um.dump();
}
