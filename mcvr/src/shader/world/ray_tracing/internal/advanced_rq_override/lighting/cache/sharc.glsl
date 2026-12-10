#ifndef ADV_LIGHTING_CACHE_SHARC_GLSL
#define ADV_LIGHTING_CACHE_SHARC_GLSL

#ifndef USE_SHARC
#    define USE_SHARC 0
#endif
#ifndef SHARC_UPDATE
#    define SHARC_UPDATE 0
#endif
#ifndef SHARC_QUERY
#    define SHARC_QUERY 0
#endif
#ifndef SHARC_ENABLE_64_BIT_ATOMICS
#    define SHARC_ENABLE_64_BIT_ATOMICS 1
#endif

#if USE_SHARC
// Self-contained SSBO-backed SHARC v1.6.5 (exact upstream HashGridCommon.h + SharcCommon.h math)
// Uses descriptor-bound SSBOs (set=4, binding=1..4) and packHalf2x16/unpackHalf2x16 instead of
// PhysicalStorageBuffer atomics or Float16 storage for full Adreno 750 Vulkan compatibility.

#define HASH_GRID_POSITION_BIT_NUM          17
#define HASH_GRID_POSITION_BIT_MASK         ((1u << HASH_GRID_POSITION_BIT_NUM) - 1u)
#define HASH_GRID_LEVEL_BIT_NUM             10
#define HASH_GRID_LEVEL_BIT_MASK            ((1u << HASH_GRID_LEVEL_BIT_NUM) - 1u)
#define HASH_GRID_NORMAL_BIT_NUM            3
#define HASH_GRID_NORMAL_BIT_MASK           ((1u << HASH_GRID_NORMAL_BIT_NUM) - 1u)
#define HASH_GRID_HASH_MAP_BUCKET_SIZE      16u
#define HASH_GRID_INVALID_HASH_KEY          uint64_t(0)
#define HASH_GRID_INVALID_CACHE_INDEX       0xFFFFFFFFu
#define HASH_GRID_USE_NORMALS               1
#define HASH_GRID_POSITION_OFFSET           vec3(0.0)
#define HASH_GRID_POSITION_BIAS             1e-4
#define HASH_GRID_NORMAL_BIAS               1e-3

#define SHARC_ACCUMULATED_FRAME_NUM_BIT_OFFSET  0u
#define SHARC_ACCUMULATED_FRAME_NUM_BIT_NUM     16u
#define SHARC_ACCUMULATED_FRAME_NUM_BIT_MASK    ((1u << SHARC_ACCUMULATED_FRAME_NUM_BIT_NUM) - 1u)
#define SHARC_STALE_FRAME_NUM_BIT_OFFSET        16u
#define SHARC_STALE_FRAME_NUM_BIT_NUM           16u
#define SHARC_STALE_FRAME_NUM_BIT_MASK          ((1u << SHARC_STALE_FRAME_NUM_BIT_NUM) - 1u)
#define SHARC_GRID_LOGARITHM_BASE               2.0
#define SHARC_BLEND_ADJACENT_LEVELS             1
#define SHARC_ACCUMULATED_FRAME_NUM_MIN         1u
#define SHARC_ACCUMULATED_FRAME_NUM_MAX         1024u
#define SHARC_STALE_FRAME_NUM_MAX               1024u
#define SHARC_SAMPLE_NUM_THRESHOLD              0u
#define SHARC_PROPAGATION_DEPTH                 4u
#define SHARC_LINEAR_PROBE_WINDOW_SIZE          8u
#define SHARC_RESAMPLING_DEPTH_MIN              1u
#define SHARC_STALE_FRAME_NUM_MIN               8u
#define SHARC_GRID_LEVEL_BIAS                   0.0

struct SharcConfig {
    uvec2 hashEntriesAddress;
    uvec2 lockAddress;
    uvec2 accumulationAddress;
    uvec2 resolvedAddress;
    vec4 cameraPosition;
    vec4 cameraPositionPrev;
    float sceneScale;
    float radianceScale;
    uint accumulationFrameNum;
    uint staleFrameNumMax;
    uint capacity;
    uint frameIndex;
    uint enableAntiFireflyFilter;
    uint useLockBuffer;
    uint debugMode;
    uint updateDownsampleFactor;
    uint resolveBaseEntry;
    uint resolveEntryCount;
    uint resolveFrameStride;
    uint reserved;
};

layout(set = 4, binding = 0, std430) readonly buffer SharcConfigBuffer {
    SharcConfig sharcConfig;
};
layout(set = 4, binding = 1, std430) buffer SharcHashEntriesSSBO {
    uint64_t data[];
} sharcHashEntriesSSBO;
layout(set = 4, binding = 2, std430) buffer SharcAccumulationSSBO {
    uvec4 data[];
} sharcAccumulationSSBO;
layout(set = 4, binding = 3, std430) buffer SharcResolvedSSBO {
    uvec4 data[];
} sharcResolvedSSBO;
layout(set = 4, binding = 4, std430) buffer SharcLockSSBO {
    uint data[];
} sharcLockSSBO;

struct HashGridParameters {
    vec3 cameraPosition;
    float logarithmBase;
    float sceneScale;
    float levelBias;
};

struct HashMapData {
    uint capacity;
};

struct SharcParameters {
    HashGridParameters gridParameters;
    HashMapData hashMapData;
    float radianceScale;
    bool enableAntiFireflyFilter;
};

struct SharcState {
#if SHARC_UPDATE
    uint cacheIndices[4];
    vec3 sampleWeights[4];
    uint pathLength;
#endif
    uint placeholder;
};

struct SharcHitData {
    vec3 positionWorld;
    vec3 normalWorld;
};

struct SharcVoxelData {
    vec3 accumulatedRadiance;
    float accumulatedSampleNum;
    uint accumulatedFrameNum;
    uint staleFrameNum;
    uint sampleDataExt;
};

struct SharcResolveParameters {
    vec3 cameraPositionPrev;
    uint accumulationFrameNum;
    uint staleFrameNumMax;
    uint frameIndex;
};

float HashGridLogBase(float x, float base) {
    return log(max(x, 1e-12)) / log(base);
}

uint HashGridHashJenkins32(uint a) {
    a = (a + 0x7ed55d16u) + (a << 12u);
    a = (a ^ 0xc761c23cu) ^ (a >> 19u);
    a = (a + 0x165667b1u) + (a << 5u);
    a = (a + 0xd3a2646cu) ^ (a << 9u);
    a = (a + 0xfd7046c5u) + (a << 3u);
    a = (a ^ 0xb55a4f09u) ^ (a >> 16u);
    return a;
}

uint HashGridHash32(uint64_t hashKey) {
    return HashGridHashJenkins32(uint(hashKey & uint64_t(0xFFFFFFFFu))) ^
           HashGridHashJenkins32(uint((hashKey >> 32u) & uint64_t(0xFFFFFFFFu)));
}

uint HashGridGetBaseSlot(const uint64_t hashKey, uint capacity) {
    return HashGridHash32(hashKey) % capacity;
}

uint HashGridGetLevel(vec3 samplePosition, HashGridParameters gridParameters) {
    vec3 d = gridParameters.cameraPosition - samplePosition;
    float distance2 = dot(d, d);
    return uint(clamp(0.5 * HashGridLogBase(distance2, gridParameters.logarithmBase) + gridParameters.levelBias,
                      1.0, float(HASH_GRID_LEVEL_BIT_MASK)));
}

float HashGridGetVoxelSize(uint gridLevel, HashGridParameters gridParameters) {
    return pow(gridParameters.logarithmBase, float(gridLevel)) /
           (gridParameters.sceneScale * pow(gridParameters.logarithmBase, gridParameters.levelBias));
}

ivec4 HashGridCalculatePositionLog(vec3 samplePosition, HashGridParameters gridParameters) {
    samplePosition += vec3(HASH_GRID_POSITION_BIAS);
    uint gridLevel = HashGridGetLevel(samplePosition, gridParameters);
    float voxelSize = HashGridGetVoxelSize(gridLevel, gridParameters);
    ivec3 gridPosition = ivec3(floor(samplePosition / voxelSize));
    return ivec4(gridPosition, int(gridLevel));
}

uint64_t HashGridComputeSpatialHash(vec3 samplePosition, vec3 sampleNormal, HashGridParameters gridParameters) {
    uvec4 gridPosition = uvec4(HashGridCalculatePositionLog(samplePosition, gridParameters));
    uint64_t hashKey =
        ((uint64_t(gridPosition.x) & uint64_t(HASH_GRID_POSITION_BIT_MASK)) << (HASH_GRID_POSITION_BIT_NUM * 0)) |
        ((uint64_t(gridPosition.y) & uint64_t(HASH_GRID_POSITION_BIT_MASK)) << (HASH_GRID_POSITION_BIT_NUM * 1)) |
        ((uint64_t(gridPosition.z) & uint64_t(HASH_GRID_POSITION_BIT_MASK)) << (HASH_GRID_POSITION_BIT_NUM * 2)) |
        ((uint64_t(gridPosition.w) & uint64_t(HASH_GRID_LEVEL_BIT_MASK)) << (HASH_GRID_POSITION_BIT_NUM * 3));
    uint normalBits =
        (sampleNormal.x + HASH_GRID_NORMAL_BIAS >= 0.0 ? 0u : 1u) +
        (sampleNormal.y + HASH_GRID_NORMAL_BIAS >= 0.0 ? 0u : 2u) +
        (sampleNormal.z + HASH_GRID_NORMAL_BIAS >= 0.0 ? 0u : 4u);
    hashKey |= (uint64_t(normalBits) << (HASH_GRID_POSITION_BIT_NUM * 3 + HASH_GRID_LEVEL_BIT_NUM));
    return hashKey;
}

uvec4 SharcPackVoxelData(vec3 radiance, float sampleNum, uint accumulatedFrameNum, uint staleFrameNum, uint sampleDataExt) {
    const float float16Max = 65504.0;
    uvec4 packedData;
    packedData.x = packHalf2x16(vec2(min(radiance.x, float16Max), min(radiance.y, float16Max)));
    packedData.y = packHalf2x16(vec2(min(radiance.z, float16Max), min(sampleNum, float16Max)));
    packedData.z = (accumulatedFrameNum & SHARC_ACCUMULATED_FRAME_NUM_BIT_MASK) |
                   ((staleFrameNum & SHARC_STALE_FRAME_NUM_BIT_MASK) << SHARC_STALE_FRAME_NUM_BIT_OFFSET);
    packedData.w = sampleDataExt;
    return packedData;
}

SharcVoxelData SharcUnpackVoxelData(uvec4 packedData) {
    vec2 rg = unpackHalf2x16(packedData.x);
    vec2 bs = unpackHalf2x16(packedData.y);
    SharcVoxelData voxelData;
    voxelData.accumulatedRadiance = vec3(rg.x, rg.y, bs.x);
    voxelData.accumulatedSampleNum = bs.y;
    voxelData.accumulatedFrameNum = (packedData.z >> SHARC_ACCUMULATED_FRAME_NUM_BIT_OFFSET) & SHARC_ACCUMULATED_FRAME_NUM_BIT_MASK;
    voxelData.staleFrameNum = (packedData.z >> SHARC_STALE_FRAME_NUM_BIT_OFFSET) & SHARC_STALE_FRAME_NUM_BIT_MASK;
    voxelData.sampleDataExt = packedData.w;
    return voxelData;
}

SharcVoxelData SharcGetVoxelData(uint cacheIndex) {
    SharcVoxelData voxelData;
    voxelData.accumulatedRadiance = vec3(0.0);
    voxelData.accumulatedSampleNum = 0.0;
    voxelData.accumulatedFrameNum = 0u;
    voxelData.staleFrameNum = 0u;
    voxelData.sampleDataExt = 0u;
    if (cacheIndex == HASH_GRID_INVALID_CACHE_INDEX) return voxelData;
    return SharcUnpackVoxelData(sharcResolvedSSBO.data[cacheIndex]);
}

float SharcLuma(vec3 color) {
    return dot(color, vec3(0.213, 0.715, 0.072));
}

bool HashMapFind(in HashMapData hashMapData, const uint64_t hashKey, inout uint cacheIndex, out uint bucketOffset) {
    const uint baseSlot = HashGridGetBaseSlot(hashKey, hashMapData.capacity);
    [[dont_unroll]]
    for (bucketOffset = 0u; bucketOffset < HASH_GRID_HASH_MAP_BUCKET_SIZE; ++bucketOffset) {
        uint slotIndex = (baseSlot + bucketOffset) % hashMapData.capacity;
        uint64_t storedHashKey = sharcHashEntriesSSBO.data[slotIndex];
        if (storedHashKey == hashKey) {
            cacheIndex = slotIndex;
            return true;
        }
    }
    return false;
}

uint HashMapFindEntry(in HashMapData hashMapData, vec3 samplePosition, vec3 sampleNormal, HashGridParameters gridParameters) {
    uint cacheIndex = HASH_GRID_INVALID_CACHE_INDEX;
    const uint64_t hashKey = HashGridComputeSpatialHash(samplePosition, sampleNormal, gridParameters);
    uint hashCollisionsNum = 0u;
    HashMapFind(hashMapData, hashKey, cacheIndex, hashCollisionsNum);
    return cacheIndex;
}

#if SHARC_UPDATE
void HashMapAtomicCompareExchange(in uint dstOffset, in uint64_t compareValue, in uint64_t value, out uint64_t originalValue) {
#if SHARC_ENABLE_64_BIT_ATOMICS
    originalValue = atomicCompSwap(sharcHashEntriesSSBO.data[dstOffset], compareValue, value);
#else
    originalValue = uint64_t(0xFFFFFFFFFFFFFFFFul);
    const uint cLock = 0xAAAAAAAAu;
    uint fuse = 0u;
    const uint fuseLength = 8u;
    bool busy = true;
    [[dont_unroll]]
    while (busy && fuse < fuseLength) {
        uint state = atomicExchange(sharcLockSSBO.data[dstOffset], cLock);
        busy = (state != 0u);
        if (state != cLock) {
            originalValue = sharcHashEntriesSSBO.data[dstOffset];
            if (originalValue == compareValue) {
                sharcHashEntriesSSBO.data[dstOffset] = value;
            }
            atomicExchange(sharcLockSSBO.data[dstOffset], state);
            fuse = fuseLength;
        }
        ++fuse;
    }
#endif
}

bool HashMapInsert(in HashMapData hashMapData, const uint64_t hashKey, out uint cacheIndex) {
    const uint baseSlot = HashGridGetBaseSlot(hashKey, hashMapData.capacity);
    [[dont_unroll]]
    for (uint bucketOffset = 0u; bucketOffset < HASH_GRID_HASH_MAP_BUCKET_SIZE; ++bucketOffset) {
        uint64_t prevHashGridKey;
        uint slotIndex = (baseSlot + bucketOffset) % hashMapData.capacity;
        HashMapAtomicCompareExchange(slotIndex, HASH_GRID_INVALID_HASH_KEY, hashKey, prevHashGridKey);
        if (prevHashGridKey == HASH_GRID_INVALID_HASH_KEY || prevHashGridKey == hashKey) {
            cacheIndex = slotIndex;
            return true;
        }
    }
    cacheIndex = HASH_GRID_INVALID_CACHE_INDEX;
    return false;
}

uint HashMapInsertEntry(in HashMapData hashMapData, vec3 samplePosition, vec3 sampleNormal, HashGridParameters gridParameters) {
    uint cacheIndex = HASH_GRID_INVALID_CACHE_INDEX;
    const uint64_t hashKey = HashGridComputeSpatialHash(samplePosition, sampleNormal, gridParameters);
    HashMapInsert(hashMapData, hashKey, cacheIndex);
    return cacheIndex;
}

void SharcAddVoxelData(in SharcParameters sharcParameters, uint cacheIndex, vec3 sampleValue, vec3 sampleWeight, uint sampleData) {
    if (cacheIndex == HASH_GRID_INVALID_CACHE_INDEX) return;

    if (sharcParameters.enableAntiFireflyFilter) {
        float scalarWeight = max(SharcLuma(sampleWeight), 1.0);
        if (scalarWeight > 2.0) {
            SharcVoxelData prevData = SharcUnpackVoxelData(sharcResolvedSSBO.data[cacheIndex]);
            float sampleNumPrev = prevData.accumulatedSampleNum;
            if (sampleNumPrev > 2.0) {
                float luminancePrev = max(SharcLuma(prevData.accumulatedRadiance), 1.0);
                float luminanceCur = max(SharcLuma(sampleValue * sampleWeight), 1.0);
                float t = clamp((sampleNumPrev - 2.0) / 10.0, 0.0, 1.0);
                float confidenceScale = mix(5.0, 10.0, t);
                sampleWeight *= clamp(confidenceScale * luminancePrev / luminanceCur, 0.0, 1.0);
            } else {
                sampleWeight /= sqrt(scalarWeight);
            }
        }
    }

    uvec3 scaledRadiance = uvec3(max(sampleValue * sampleWeight * sharcParameters.radianceScale, vec3(0.0)));
    if (scaledRadiance.x != 0u) atomicAdd(sharcAccumulationSSBO.data[cacheIndex].x, scaledRadiance.x);
    if (scaledRadiance.y != 0u) atomicAdd(sharcAccumulationSSBO.data[cacheIndex].y, scaledRadiance.y);
    if (scaledRadiance.z != 0u) atomicAdd(sharcAccumulationSSBO.data[cacheIndex].z, scaledRadiance.z);
    if (sampleData != 0u) atomicAdd(sharcAccumulationSSBO.data[cacheIndex].w, sampleData);
}
#endif

void SharcInit(inout SharcState sharcState) {
#if SHARC_UPDATE
    sharcState.pathLength = 0u;
#endif
}

void SharcUpdateMiss(in SharcParameters sharcParameters, in SharcState sharcState, vec3 radiance) {
#if SHARC_UPDATE
    for (uint i = 0u; i < sharcState.pathLength; ++i) {
        SharcAddVoxelData(sharcParameters, sharcState.cacheIndices[i], radiance, sharcState.sampleWeights[i], 0u);
    }
#endif
}

bool SharcUpdateHit(in SharcParameters sharcParameters, inout SharcState sharcState, SharcHitData sharcHitData, vec3 directLighting, float random) {
    bool continueTracing = true;
#if SHARC_UPDATE
    uint cacheIndex = HashMapInsertEntry(sharcParameters.hashMapData, sharcHitData.positionWorld, sharcHitData.normalWorld, sharcParameters.gridParameters);
    vec3 sharcRadiance = directLighting;

    uint resamplingDepth = uint(round(mix(float(SHARC_RESAMPLING_DEPTH_MIN), float(SHARC_PROPAGATION_DEPTH - 1u), random)));
    if (resamplingDepth <= sharcState.pathLength) {
        SharcVoxelData voxelData = SharcGetVoxelData(cacheIndex);
        if (voxelData.accumulatedSampleNum > float(SHARC_SAMPLE_NUM_THRESHOLD)) {
            sharcRadiance = voxelData.accumulatedRadiance;
            continueTracing = false;
        }
    }

    if (continueTracing) {
        SharcAddVoxelData(sharcParameters, cacheIndex, directLighting, vec3(1.0), 1u);
    }

    for (uint i = 0u; i < sharcState.pathLength; ++i) {
        SharcAddVoxelData(sharcParameters, sharcState.cacheIndices[i], sharcRadiance, sharcState.sampleWeights[i], 0u);
    }
    for (uint i = sharcState.pathLength; i > 0u; --i) {
        sharcState.cacheIndices[i] = sharcState.cacheIndices[i - 1u];
        sharcState.sampleWeights[i] = sharcState.sampleWeights[i - 1u];
    }
    sharcState.cacheIndices[0] = cacheIndex;
    sharcState.sampleWeights[0] = vec3(1.0);
    sharcState.pathLength = min(sharcState.pathLength + 1u, SHARC_PROPAGATION_DEPTH - 1u);
#endif
    return continueTracing;
}

void SharcSetThroughput(inout SharcState sharcState, vec3 throughput) {
#if SHARC_UPDATE
    for (uint i = 0u; i < sharcState.pathLength; ++i) {
        sharcState.sampleWeights[i] *= throughput;
    }
#endif
}

bool SharcGetCachedRadiance(in SharcParameters sharcParameters, in SharcHitData sharcHitData, out vec3 radiance, bool debug) {
    if (debug) radiance = vec3(0.0);
    const float sampleThreshold = debug ? 0.0 : float(SHARC_SAMPLE_NUM_THRESHOLD);
    uint cacheIndex = HashMapFindEntry(sharcParameters.hashMapData, sharcHitData.positionWorld, sharcHitData.normalWorld, sharcParameters.gridParameters);
    if (cacheIndex == HASH_GRID_INVALID_CACHE_INDEX) return false;
    SharcVoxelData voxelData = SharcGetVoxelData(cacheIndex);
    if (voxelData.accumulatedSampleNum > sampleThreshold) {
        radiance = voxelData.accumulatedRadiance;
        return true;
    }
    return false;
}

int SharcGetGridDistance2(ivec3 position) {
    return position.x * position.x + position.y * position.y + position.z * position.z;
}

uint64_t SharcGetAdjacentLevelHashKey(uint64_t hashKey, HashGridParameters gridParameters, vec3 cameraPositionPrev) {
    const int signBit = 1 << (HASH_GRID_POSITION_BIT_NUM - 1);
    const int signMask = ~((1 << HASH_GRID_POSITION_BIT_NUM) - 1);

    ivec3 gridPosition;
    gridPosition.x = int((hashKey >> (HASH_GRID_POSITION_BIT_NUM * 0)) & uint64_t(HASH_GRID_POSITION_BIT_MASK));
    gridPosition.y = int((hashKey >> (HASH_GRID_POSITION_BIT_NUM * 1)) & uint64_t(HASH_GRID_POSITION_BIT_MASK));
    gridPosition.z = int((hashKey >> (HASH_GRID_POSITION_BIT_NUM * 2)) & uint64_t(HASH_GRID_POSITION_BIT_MASK));

    gridPosition.x = ((gridPosition.x & signBit) != 0) ? (gridPosition.x | signMask) : gridPosition.x;
    gridPosition.y = ((gridPosition.y & signBit) != 0) ? (gridPosition.y | signMask) : gridPosition.y;
    gridPosition.z = ((gridPosition.z & signBit) != 0) ? (gridPosition.z | signMask) : gridPosition.z;

    int level = int((hashKey >> (HASH_GRID_POSITION_BIT_NUM * 3)) & uint64_t(HASH_GRID_LEVEL_BIT_MASK));
    float voxelSize = HashGridGetVoxelSize(uint(level), gridParameters);

    ivec3 cameraGridPosition = ivec3(floor((gridParameters.cameraPosition + HASH_GRID_POSITION_OFFSET) / voxelSize));
    int cameraDistance = SharcGetGridDistance2(cameraGridPosition - gridPosition);

    ivec3 cameraGridPositionPrev = ivec3(floor((cameraPositionPrev + HASH_GRID_POSITION_OFFSET) / voxelSize));
    int cameraDistancePrev = SharcGetGridDistance2(cameraGridPositionPrev - gridPosition);

    if (cameraDistance < cameraDistancePrev) {
        gridPosition = ivec3(floor(vec3(gridPosition) / gridParameters.logarithmBase));
        level = min(level + 1, int(HASH_GRID_LEVEL_BIT_MASK));
    } else {
        gridPosition = ivec3(floor(vec3(gridPosition) * gridParameters.logarithmBase));
        level = max(level - 1, 1);
    }

    uint64_t modifiedHashGridKey =
        ((uint64_t(gridPosition.x) & uint64_t(HASH_GRID_POSITION_BIT_MASK)) << (HASH_GRID_POSITION_BIT_NUM * 0)) |
        ((uint64_t(gridPosition.y) & uint64_t(HASH_GRID_POSITION_BIT_MASK)) << (HASH_GRID_POSITION_BIT_NUM * 1)) |
        ((uint64_t(gridPosition.z) & uint64_t(HASH_GRID_POSITION_BIT_MASK)) << (HASH_GRID_POSITION_BIT_NUM * 2)) |
        ((uint64_t(level) & uint64_t(HASH_GRID_LEVEL_BIT_MASK)) << (HASH_GRID_POSITION_BIT_NUM * 3));
    modifiedHashGridKey |= hashKey & (uint64_t(HASH_GRID_NORMAL_BIT_MASK) << (HASH_GRID_POSITION_BIT_NUM * 3 + HASH_GRID_LEVEL_BIT_NUM));
    return modifiedHashGridKey;
}

void SharcResolveEntry(uint entryIndex, SharcParameters sharcParameters, SharcResolveParameters resolveParameters) {
    if (entryIndex >= sharcParameters.hashMapData.capacity) return;

    uint64_t hashKey = sharcHashEntriesSSBO.data[entryIndex];
    if (hashKey == HASH_GRID_INVALID_HASH_KEY) return;

    uvec4 accumulatedData = sharcAccumulationSSBO.data[entryIndex];
    uvec4 resolvedData = sharcResolvedSSBO.data[entryIndex];
    SharcVoxelData sharcVoxelData = SharcUnpackVoxelData(resolvedData);

    float sampleNum = float(accumulatedData.w);
    float sampleNumPrev = sharcVoxelData.accumulatedSampleNum;
    uint accumulatedFrameNum = sharcVoxelData.accumulatedFrameNum + 1u;
    uint staleFrameNum = (sampleNum != 0.0) ? 0u : (sharcVoxelData.staleFrameNum + 1u);

    uint staleFrameNumMax = clamp(resolveParameters.staleFrameNumMax, SHARC_STALE_FRAME_NUM_MIN, SHARC_STALE_FRAME_NUM_MAX);
    if (staleFrameNum >= staleFrameNumMax) {
        sharcHashEntriesSSBO.data[entryIndex] = HASH_GRID_INVALID_HASH_KEY;
        sharcAccumulationSSBO.data[entryIndex] = uvec4(0u);
        sharcResolvedSSBO.data[entryIndex] = uvec4(0u);
        return;
    } else if (sampleNum == 0.0) {
        atomicAdd(sharcResolvedSSBO.data[entryIndex].z,
                  (1u << SHARC_ACCUMULATED_FRAME_NUM_BIT_OFFSET) | (1u << SHARC_STALE_FRAME_NUM_BIT_OFFSET));
        return;
    }

    if (sampleNumPrev == 0.0) {
        for (uint i = entryIndex + 1u; i < entryIndex + 1u + SHARC_LINEAR_PROBE_WINDOW_SIZE; ++i) {
            uint slotIndex = i % sharcParameters.hashMapData.capacity;
            uint64_t hashKeyOld = sharcHashEntriesSSBO.data[slotIndex];
            if (hashKeyOld == hashKey) {
                resolvedData = sharcResolvedSSBO.data[slotIndex];
                sharcVoxelData = SharcUnpackVoxelData(resolvedData);
                sampleNumPrev = sharcVoxelData.accumulatedSampleNum;
                accumulatedFrameNum = sharcVoxelData.accumulatedFrameNum + 1u;
                staleFrameNum = 0u;
                break;
            }
        }
    }

    vec3 accumulatedRadiance = vec3(accumulatedData.xyz) / sharcParameters.radianceScale;
    vec3 accumulatedRadiancePrev = sharcVoxelData.accumulatedRadiance;

    uint accumulationFrameNum = clamp(resolveParameters.accumulationFrameNum, SHARC_ACCUMULATED_FRAME_NUM_MIN, SHARC_ACCUMULATED_FRAME_NUM_MAX);
    if (accumulatedFrameNum > accumulationFrameNum) {
        float normalizationScale = float(accumulationFrameNum) / float(accumulatedFrameNum);
        accumulatedFrameNum = accumulationFrameNum;
        sampleNumPrev *= normalizationScale;
    }

    accumulatedRadiance /= max(sampleNum, 1e-6);
    float sampleTotalInv = 1.0 / (sampleNumPrev + sampleNum);
    accumulatedRadiance = sampleNumPrev * sampleTotalInv * accumulatedRadiancePrev + sampleNum * sampleTotalInv * accumulatedRadiance;
    float accumulatedSampleNum = sampleNumPrev + sampleNum;

    vec3 cameraOffset = sharcParameters.gridParameters.cameraPosition - resolveParameters.cameraPositionPrev;
    if ((dot(cameraOffset, cameraOffset) > 1e-6) && (accumulatedFrameNum <= 2u)) {
        uint64_t adjacentLevelHashKey = SharcGetAdjacentLevelHashKey(hashKey, sharcParameters.gridParameters, resolveParameters.cameraPositionPrev);
        uint cacheIndex = HASH_GRID_INVALID_CACHE_INDEX;
        uint hashCollisionsNum = 0u;
        if (HashMapFind(sharcParameters.hashMapData, adjacentLevelHashKey, cacheIndex, hashCollisionsNum)) {
            SharcVoxelData adjacentVoxelDataPrev = SharcUnpackVoxelData(sharcResolvedSSBO.data[cacheIndex]);
            float adjacentSampleNum = adjacentVoxelDataPrev.accumulatedSampleNum;
            if (adjacentSampleNum > float(SHARC_SAMPLE_NUM_THRESHOLD)) {
                float blendWeight = 1.0 / (adjacentSampleNum + accumulatedSampleNum);
                accumulatedRadiance = adjacentSampleNum * blendWeight * adjacentVoxelDataPrev.accumulatedRadiance +
                                      accumulatedSampleNum * blendWeight * accumulatedRadiance;
                accumulatedSampleNum += adjacentSampleNum;
            }
        }
    }

    sharcResolvedSSBO.data[entryIndex] = SharcPackVoxelData(accumulatedRadiance, accumulatedSampleNum,
                                                            accumulatedFrameNum, staleFrameNum, sharcVoxelData.sampleDataExt);
    sharcAccumulationSSBO.data[entryIndex] = uvec4(0u);
}

SharcParameters makeSharcParameters() {
    HashMapData hashMapData;
    hashMapData.capacity = sharcConfig.capacity;

    HashGridParameters gridParameters;
    gridParameters.cameraPosition = sharcConfig.cameraPosition.xyz;
    gridParameters.logarithmBase = SHARC_GRID_LOGARITHM_BASE;
    gridParameters.sceneScale = sharcConfig.sceneScale;
    gridParameters.levelBias = SHARC_GRID_LEVEL_BIAS;

    SharcParameters sharcParameters;
    sharcParameters.gridParameters = gridParameters;
    sharcParameters.hashMapData = hashMapData;
    sharcParameters.radianceScale = sharcConfig.radianceScale;
    sharcParameters.enableAntiFireflyFilter = sharcConfig.enableAntiFireflyFilter != 0u;
    return sharcParameters;
}

bool isSharcCellSafeForQuery(vec3 positionWorld, float hitDistance, float surfaceFootprint) {
    SharcParameters sharcParameters = makeSharcParameters();
    uint level = HashGridGetLevel(positionWorld, sharcParameters.gridParameters);
    float voxelSize = HashGridGetVoxelSize(level, sharcParameters.gridParameters);
    if (hitDistance < voxelSize) { return false; }
    return max(surfaceFootprint, 0.0) > voxelSize;
}

bool sharcQueryRadiance(
    vec3 positionWorld, vec3 normalWorld, float hitDistance, float surfaceFootprint, out vec3 cachedRadiance) {
    cachedRadiance = vec3(0.0);
    SharcParameters sharcParameters = makeSharcParameters();
    if (!isSharcCellSafeForQuery(positionWorld, hitDistance, surfaceFootprint)) { return false; }

    SharcHitData sharcHitData;
    sharcHitData.positionWorld = positionWorld;
    sharcHitData.normalWorld = normalWorld;
    return SharcGetCachedRadiance(sharcParameters, sharcHitData, cachedRadiance, false);
}
#endif

#endif
