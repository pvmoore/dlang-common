module common.containers.hashmap;

// Notes:
//  Pass by ref if you need to modify the hashmap
//

struct hashmap(K,V) {
    uint length()   { return impl ? impl.numKeys : 0; }
    uint capacity() { return impl ? impl.keys.length.as!uint : 0; }
    bool isEmpty()  { return length() == 0; }

    /**
     * Set the value for the given key.
     * If the key already exists, its value will be updated.
     * eg.
     *  map[key] = value
     */
    void opIndexAssign(V value, K key) {
        static if(isObject!K) assert(key !is null);
        if(!impl) impl = create!(K,V)();

        impl.add(key, value);
    }

    /**
     * Perform an operation on the value associated with the given key.
     * If the key does not exist, it will be added.
     * eg.
     *  map[key] op= value
     */
    void opIndexOpAssign(op)(V value, K key) {
        static if(isObject!K) assert(key !is null);
        if(!impl) impl = create!(K,V)();

        assert(false, "todo");
    }

    /**
     * Get the value associated with the given key.
     * Returns V.init if the key is not found.
     * eg.
     *  value = map[key]
     */
    V opIndex(K key) {
        static if(isObject!K) assert(key !is null);
        if(!impl) return V.init;

        return impl.get(key);
    }

    /**
     * Get a pointer to the value associated with the given key.
     * Returns null if the key is not found.
     * eg.
     *  valuePtr = map.getPtr(key)
     */
    V* getPtr(K key) {
        static if(isObject!K) assert(key !is null);
        if(!impl) return null;

        return impl.getPtr(key);
    }

    /**
     * Check if the given key exists in the hashmap.
     * Returns true if the key exists, false otherwise.
     */
    bool containsKey(K key) {
        static if(isObject!K) assert(key !is null);
        if(!impl) return false;

        return impl.findSlotForKey(key) != -1;
    }

    /**
     * Remove the value associated with the given key.
     * Returns the removed value, or V.init if the key was not found.
     * eg.
     *  value = map.remove(key)
     */
    V remove(K key) {
        static if(isObject!K) assert(key !is null);
        if(!impl) return V.init;

        return impl.remove(key);
    }

    void clear() {
        if(impl) {
            impl.clear();
        }
    }

    /**
     * Return a new array containing all keys in the map (in undefined order)
     */
    K[] keys() {
        if(!impl) return null;
        return impl.getKeys();
    }

    /**
     * Return a new array containing all values in the map (in undefined order)
     */
    V[] values() {
        if(!impl) return null;
        return impl.getValues();
    }

    /**
     * Return a range of keys (in undefined order).
     */
    auto byKey() {
        static struct Range {
            const(K)[] keys;
            uint i;
            auto front() { return keys[i]; }
            bool empty() { return i >= keys.length; }
            void popFront() { i++; }
        }
        return Range(keys());
    }
    /**
     * Return a range of values (in undefined order).
     */
    auto byValue() {
        static struct Range {
            V[] values;
            uint i;
            auto front() { return values[i]; }
            bool empty() { return i >= values.length; }
            void popFront() { i++; }
        }
        return Range(values());
    }
    /**
     * Return a range of key,value entries (in undefined order).
     */
    auto byKeyValue() {
        static struct Entry {
            K key;
            V value;
        }
        static struct Range {
            K[] keys;
            V[] values;
            uint i;
            auto front() { return Entry(keys[i], values[i]); }
            bool empty() { return i >= keys.length; }
            void popFront() { i++; }
        }
        return Range(keys(), values());
    }
    /**
     * Rehash the map to optimise memory usage or change the load factor
     */
    void rehash(ulong capacity, float loadFactor) {
        assert(isPowerOf2(capacity), "capacity must be a power of 2");
        assert(loadFactor > 0 && loadFactor <= 1.0, "loadFactor must be > 0.0 and  <= 1.0");
        todo("not implemented");
    }
    /**
     * Add or replace a Key,Value in the map, applying one of the two mapping functions.
     *
     * params:
     *    createFunc: Function to call if the key is not found. Modify the value as required and
     *                then return true to add the value to the map.
     *
     *    updateFunc: Function to call if the key is found. Modify the value as required
     *                then return true to update the value in the map or false to remove it
     *
     * Returns the new value in the map (or V.init if the key is no longer in the map)
     */
    V compute(K key, bool delegate(K, V*) createFunc, bool delegate(K, V*) updateFunc) {
        static if(isObject!K) assert(key !is null);
        assert(createFunc !is null);
        assert(updateFunc !is null);
        if(!impl) impl = create!(K,V)();

        return impl.compute(key, createFunc, updateFunc);
    }
private:
    Impl!(K,V)* impl;
}

//══════════════════════════════════════════════════════════════════════════════════════════════════
private:

import common.all;
import common.containers.containers_internal;

struct Impl(K,V) {
    uint numKeys;
    uint mask;
    uint[] flags;
    K[] keys;
    V[] values;

    float loadFactor;
    uint numKeysThreshold;       // numKeys value which will trigger a rehash

    void add(K key, V value) {
        uint slot = getSlot(key);

        // Find a free slot for this key. Or update the value in an existing slot
        while(true) {
            if(!isOccupied(slot)) {
                // This slot is free
                setKeyValue(slot, key, value);
                return;
            }

            // This slot is occupied

            if(keys[slot] == key) {
                // Update the value in this slot
                values[slot] = value;
                return;
            }

            // Continue looping
            slot = nextSlot(slot);
        }
    }
    V get(K key) {
        uint slot = findSlotForKey(key);
        if(slot != -1) {
            return values[slot];
        }
        return V.init;
    }
    V* getPtr(K key) {
        uint slot = findSlotForKey(key);
        if(slot == -1) return null;
        return &values[slot];
    }
    V remove(K key) {
        int foundSlot = findSlotForKey(key);
        if(foundSlot == -1) return V.init;

        numKeys--;
        V value = values[foundSlot];
        uint freeSlot = foundSlot.as!uint;
        setFree(freeSlot);

        // We need to adjust slots below this one until we find an unoccupied slot
        uint slot = nextSlot(freeSlot);
        uint distanceFromFreeSlot = 1;
        while(true) {
            if(isOccupied(slot)) {
                // If the key in this slot hashes to a slot that is equal to the free slot or before the free
                // slot then we need to move it into the free slot. Repeat this process for the newly freed slot
                // until we reach an unoccupied slot
                uint keySlot = getSlot(keys[slot]);
                long distance = slot.as!long - keySlot.as!long;
                distance = distance < 0 ? (distance + keys.length) : distance;

                if(distance >= distanceFromFreeSlot) {
                    // This key can be moved into the free slot
                    setOccupied(freeSlot);
                    keys[freeSlot]   = keys[slot];
                    values[freeSlot] = values[slot];

                    // This slot is now the new free slot
                    setFree(slot);
                    freeSlot = slot;
                    distanceFromFreeSlot = 0;
                }

                // Keep looping
                slot = nextSlot(slot);
                distanceFromFreeSlot++;
            } else {
                // This slot is unoccupied. We are done
                break;
            }
        }

        return value;
    }
    void clear() {
        numKeys = 0;
        flags[] = 0;
        // Ensure all keys and values are wiped so that we don't hold weak references to them
        keys[] = K.init;
        values[] = V.init;
    }
    K[] getKeys() {
        K[] result = new K[numKeys];
        uint j;
        foreach(slot; 0..keys.length.as!uint) {
            if(isOccupied(slot)) {
                result[j++] = keys[slot];
            }
        }
        return result;
    }
    V[] getValues() {
        V[] result = new V[numKeys];
        uint j;
        foreach(slot; 0..values.length.as!uint) {
            if(isOccupied(slot)) {
                result[j++] = values[slot];
            }
        }
        return result;
    }
    V compute(K key, bool delegate(K, V*) createFunc, bool delegate(K, V*) updateFunc) {
        long slot = findSlotForKey(key);
        if(slot == -1) {
            // Create the value (if required)
            V value;
            if(createFunc(key, &value)) {

                // Since we know that this key is not in the map we can just find the next free slot
                uint slot2 = getSlot(key);
                while(isOccupied(slot2)) {
                    slot2 = nextSlot(slot2);
                }
                // This slot is free
                setKeyValue(slot2, key, value);
                return value;
            }
            return V.init;
        }
        // Update the value in the map
        V* valuePtr = &values[slot];
        if(updateFunc(key, valuePtr)) {
            // updateFunc returned true, indicating the value was updated successfully
            return *valuePtr;
        }
        // updateFunc returned false, indicating the value should be removed from the map
        remove(key);
        return V.init;
    }

    uint getSlot(K key) {
        return (getHash(key) & mask).as!uint;
    }
    uint nextSlot(uint slot) {
        return (slot+1) & mask;
    }
    bool isOccupied(uint slot) {
        uint u = slot >>> 5;
        uint r = slot & 31;
        return ((flags[u] >>> r) & 1) == 1;
    }
    void setOccupied(uint slot) {
        uint u = slot >>> 5;
        uint r = slot & 31;
        flags[u] |= (1 << r);
    }
    void setFree(uint slot) {
        assert(isOccupied(slot));
        uint u = slot >>> 5;
        uint r = slot & 31;
        // flags[u] &= ~(1 << r);
        flags[u] ^= (1 << r);
    }
    void setKeyValue(uint slot, K key, V value) {
        keys[slot] = key;
        values[slot] = value;
        numKeys++;
        setOccupied(slot);

        if(numKeys >= numKeysThreshold) {
            expand(&this);
        }
    }
    /**
     * Find the slot for a given key.
     * Returns -1 if not found
     */
    int findSlotForKey(K key) {
        uint slot = getSlot(key);

        // Use equality to check each slot until we find the key or an unoccupied slot
        while(isOccupied(slot)) {
            if(keys[slot] == key) return slot;
            slot = nextSlot(slot);
        }

        return -1;
    }
}

/**
 * Double the capacity of the map.
 */
void expand(K,V)(Impl!(K,V)* m) {
    K[] oldKeys        = m.keys;
    uint[] oldFlags    = m.flags;
    V[] oldValues      = m.values;
    uint length        = (m.keys.length * 2).as!uint;

    m.mask             = length - 1;
    m.keys             = new K[length];
    m.flags            = new uint[length / 32 + 1];
    m.values           = new V[length];
    m.numKeysThreshold = (length * m.loadFactor).as!uint;

    uint u   = 0;
    uint bit = 1;
    uint f   = oldFlags[u];

    foreach(oldKey; 0..oldKeys.length) {
        if(f & bit) {
            // this slot is occupied
            uint newSlot = m.getSlot(oldKeys[oldKey]);
            while(m.isOccupied(newSlot)) newSlot = m.nextSlot(newSlot);

            m.setOccupied(newSlot);
            m.keys[newSlot]   = oldKeys[oldKey];
            m.values[newSlot] = oldValues[oldKey];
        }

        bit <<= 1;
        if(!bit) {
            u++;
            bit = 1;
            f = oldFlags[u];
        }
    }
}

auto create(K,V)() {
    enum capacity = 16;

    return new Impl!(K,V)(
        numKeys          : 0,
        mask             : capacity - 1,
        flags            : new uint[capacity / 32 + 1],
        keys             : new K[capacity],
        values           : new V[capacity],
        loadFactor       : 0.75,
        numKeysThreshold : (capacity * 0.75).as!uint
    );
}

ulong getHash(K)(K key) {
    static if(is(K==string)) {
        ulong hash = djb2_hash(key);
    } else static if((isStruct!K || isObject!K) && hasMethodWithName!(K,"toHash")) {
        // Call toHash if K implements it
        ulong hash = key.toHash();
    } else static if(is(K : uint)) {
        ulong hash = hash6(key);
    } else static if(is(K : ulong)) {
        ulong hash = hash3(key);
    } else static if(is(K == float)) {
        // float use the ulong hash on the raw bits
        uint k = *((&key).as!(uint*));
        ulong hash = hash6(k);
    } else static if(is(K == double)) {
        // double use the ulong hash on the raw bits
        ulong k = *((&key).as!(ulong*));
        ulong hash = hash3(k);
    } else static if(isStruct!K) {
        static if(K.sizeof == 8) {
            ulong k = *((&key).as!(ulong*));
            ulong hash = hash3(k);
        } else static if(K.sizeof == 4) {
            uint k = *((&key).as!(uint*));
            ulong hash = hash6(k);
        } else {
            ulong hash = djb2_hash(&key, K.sizeof);
        }
    } else {
        // todo - We could hash the raw bytes of this type here instead
        TypeInfo t = typeid(typeof(key));
        ulong hash = t.getHash(&key);
    }
    return hash;
}
