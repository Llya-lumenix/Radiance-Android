#ifndef ADV_RAYQUERY_SHIM_GLSL
#define ADV_RAYQUERY_SHIM_GLSL

#ifndef ADV_CLOUD_MODE
#    define ADV_CLOUD_MODE 1u
#endif
#ifndef ADV_RQ_SURFACE_MODE
#    define ADV_RQ_SURFACE_MODE 0
#endif

// Candidate-hit built-in shims so upstream advanced/scene/materials/any_hit.glsl and
// advanced/util/vista.glsl execute 100% verbatim inside VK_KHR_ray_query compute shaders.
uint advRqInstanceCustomIndex;
uint advRqGeometryIndex;
int advRqPrimitiveID;
float advRqHitT;
mat4x3 advRqObjectToWorld;
mat4x3 advRqWorldToObject;
vec3 advRqWorldRayOrigin;
vec3 advRqWorldRayDirection;
uint advRqHitKind;

#define gl_InstanceCustomIndexEXT advRqInstanceCustomIndex
#define gl_GeometryIndexEXT advRqGeometryIndex
#define gl_PrimitiveID advRqPrimitiveID
#define gl_HitTEXT advRqHitT
#define gl_ObjectToWorldEXT advRqObjectToWorld
#define gl_ObjectToWorld3x4EXT advRqObjectToWorld
#define gl_WorldToObject3x4EXT advRqWorldToObject
#define gl_WorldRayOriginEXT advRqWorldRayOrigin
#define gl_WorldRayDirectionEXT advRqWorldRayDirection
#define gl_HitKindEXT advRqHitKind
#ifndef gl_HitKindFrontFacingTriangleEXT
#    define gl_HitKindFrontFacingTriangleEXT 0xFEu
#endif
#ifndef gl_HitKindBackFacingTriangleEXT
#    define gl_HitKindBackFacingTriangleEXT 0xFFu
#endif

#include "util/vista.glsl"
#include "scene/materials/any_hit.glsl"
#ifdef ADV_RQ_RESTIR_SHADOW
#    include "lighting/shadow/water.glsl"
#endif

uint advRqSanitizeFlags(uint flags) {
    return flags & (gl_RayFlagsOpaqueEXT | gl_RayFlagsNoOpaqueEXT | gl_RayFlagsTerminateOnFirstHitEXT |
                    gl_RayFlagsCullBackFacingTrianglesEXT | gl_RayFlagsCullFrontFacingTrianglesEXT |
                    gl_RayFlagsCullOpaqueEXT | gl_RayFlagsCullNoOpaqueEXT);
}

vec2 advRqLoadCandidateBuiltins(rayQueryEXT rq, vec3 origin, vec3 direction) {
    advRqInstanceCustomIndex = uint(rayQueryGetIntersectionInstanceCustomIndexEXT(rq, false));
    advRqGeometryIndex = uint(rayQueryGetIntersectionGeometryIndexEXT(rq, false));
    advRqPrimitiveID = rayQueryGetIntersectionPrimitiveIndexEXT(rq, false);
    advRqHitT = rayQueryGetIntersectionTEXT(rq, false);
    advRqObjectToWorld = rayQueryGetIntersectionObjectToWorldEXT(rq, false);
    advRqWorldToObject = rayQueryGetIntersectionWorldToObjectEXT(rq, false);
    advRqWorldRayOrigin = origin;
    advRqWorldRayDirection = direction;
    advRqHitKind = rayQueryGetIntersectionFrontFaceEXT(rq, false) ? gl_HitKindFrontFacingTriangleEXT
                                                                  : gl_HitKindBackFacingTriangleEXT;
    return rayQueryGetIntersectionBarycentricsEXT(rq, false);
}

#ifdef ADV_SCENE_HIT_GLSL
layout(set = 4, binding = 5, std430) readonly buffer AdvRqHitCategoryBuffer {
    uint count;
    uint packed[];
} advRqHitCategories;


#if ADV_RQ_SURFACE_MODE == 0
bool advRqIsPrimaryWaterMaterial(
    uint instanceMask, uint packedData, MaterialVertex m0, vec2 uv, float lod, vec3 p0, vec3 p1, vec3 p2) {
    if ((instanceMask & BOAT_WATER_MASK) != 0u || hasWaterMaterial(m0)) { return true; }
    if (!hasTexture(packedData)) { return false; }
    int flagTexture = mapping.entries[m0.textureID].flag;
    if (flagTexture < 0) { return false; }
    ivec4 flags = ivec4(round(sampleTexture(textures[nonuniformEXT(flagTexture)], uv, ceil(lod), false) * 255.0));
    if ((flags.r & 0x1) == 0) { return false; }
    vec3 normal = normalize(transpose(mat3(advRqWorldToObject)) * cross(p1 - p0, p2 - p0));
    return abs(normal.y) > 0.75;
}
#endif

#if ADV_RQ_SURFACE_MODE == 1 && ADV_HIT_WITH_TRANSMISSION != 0
void advRqAccumulateDiffuseTransmission(vec2 hitAttributes, inout HitPayload payload) {
    float currentMaximum =
        max(float(payload.transmission.r), max(float(payload.transmission.g), float(payload.transmission.b)));
    if (currentMaximum <= 1e-3) { return; }

    AnyHitMaterial transmissionMaterial = loadAnyHitMaterial(hitAttributes, 0.0, 0.0, false, false);
    if (!transmissionMaterial.isCovered || transmissionMaterial.isWater || transmissionMaterial.isCloud) { return; }
    if (!transmissionMaterial.isTransparent) {
        payload.transmission = f16vec3(0.0);
        return;
    }
    payload.transmission *= f16vec3(anyHitTransmission(transmissionMaterial));
    float maximum =
        max(float(payload.transmission.r), max(float(payload.transmission.g), float(payload.transmission.b)));
    if (maximum <= 1e-3) { payload.transmission = f16vec3(0.0); }
}
#endif

void advTraceSurfaceRay(accelerationStructureEXT tlas,
                        uint flags,
                        uint mask,
                        vec3 origin,
                        float tMin,
                        vec3 direction,
                        float tMax,
                        inout HitPayload payload) {
    rayQueryEXT rq;
    rayQueryInitializeEXT(rq, tlas, advRqSanitizeFlags(flags), mask, origin, tMin, direction, tMax);
    while (rayQueryProceedEXT(rq)) {
        if (rayQueryGetIntersectionTypeEXT(rq, false) == gl_RayQueryCandidateIntersectionTriangleEXT) {
            vec2 hitAttributes = advRqLoadCandidateBuiltins(rq, origin, direction);
            if (isVistaCovered(worldUBO, advRqInstanceCustomIndex, hitAttributes)) { continue; }

#if ADV_RQ_SURFACE_MODE == 0
            // Exact upstream primary.rahit / transport.rahit (ADV_PATH_ANY_HIT_PRIMARY)
            uint instanceIndex = advRqInstanceCustomIndex;
            uint instanceMask = loadInstanceMask(instanceIndex);
            if ((instanceMask & CLOUD_MASK) != 0u && ADV_CLOUD_MODE != 1u) { continue; }
            uint geometryBufferIndex = getGeometryBufferIndex(instanceIndex, advRqGeometryIndex);
            uint i0, i1, i2;
            loadTriangleIndices(geometryBufferIndex, advRqPrimitiveID, i0, i1, i2);
            uvec2 info = loadMaterialFlagsAndTexture(geometryBufferIndex, i0);
            MaterialVertex m0;
            m0.packedData = info.x;
            m0.textureID = info.y;
            uint packedData = m0.packedData;
            uint alphaMode = getAlphaMode(packedData);
            if (alphaMode == ALPHA_MODE_OPAQUE && payload.role != ADV_TRACE_ROLE_SECONDARY_OPAQUE) {
                rayQueryConfirmIntersectionEXT(rq);
                continue;
            }
            if (hasWaterMaterial(m0)) {
                if (payload.role != ADV_TRACE_ROLE_SECONDARY_OPAQUE) { rayQueryConfirmIntersectionEXT(rq); }
                continue;
            }
            m0 = loadMaterialVertex(geometryBufferIndex, i0);
            PositionVertex p0 = loadPositionVertex(geometryBufferIndex, i0);
            PositionVertex p1 = loadPositionVertex(geometryBufferIndex, i1);
            PositionVertex p2 = loadPositionVertex(geometryBufferIndex, i2);
            MaterialVertex m1 = loadMaterialVertex(geometryBufferIndex, i1);
            MaterialVertex m2 = loadMaterialVertex(geometryBufferIndex, i2);
            bool shouldUseTexture = hasTexture(packedData);
            bool shouldUseColorLayer = hasColorLayer(packedData);
            vec3 bary = vec3(1.0 - hitAttributes.x - hitAttributes.y, hitAttributes.x, hitAttributes.y);

            vec2 uv = vec2(0.0);
            float lod = 0.0;
            vec4 albedo = vec4(1.0);
            if (shouldUseTexture) {
                uv = bary.x * m0.textureUV + bary.y * m1.textureUV + bary.z * m2.textureUV;
                vec2 atlasMin = min(m0.textureUV, min(m1.textureUV, m2.textureUV));
                vec2 atlasMax = max(m0.textureUV, max(m1.textureUV, m2.textureUV));
                vec3 dPdu, dPdv;
                computedposduDv(p0.pos, p1.pos, p2.pos, m0.textureUV, m1.textureUV, m2.textureUV, dPdu, dPdv);
                float coneRadius = payload.coneWidth + advRqHitT * payload.coneSpread;
                lod = lodWithCone(textures[nonuniformEXT(m0.textureID)], uv, max(coneRadius, 0.0), dPdu, dPdv);
                albedo = sampleLabPbrAlbedo(textures[nonuniformEXT(m0.textureID)], uv, atlasMin, atlasMax, lod, alphaMode);
            }

            bool isWater = advRqIsPrimaryWaterMaterial(instanceMask, packedData, m0, uv, lod, p0.pos, p1.pos, p2.pos);
            if (isWater) {
                if (payload.role != ADV_TRACE_ROLE_SECONDARY_OPAQUE) { rayQueryConfirmIntersectionEXT(rq); }
                continue;
            }

            float colorAlpha = shouldUseColorLayer
                                   ? bary.x * m0.colorLayer.a + bary.y * m1.colorLayer.a + bary.z * m2.colorLayer.a
                                   : 1.0;
            float alpha = clamp(albedo.a * colorAlpha, 0.0, 1.0);
            if (!isAlphaCovered(alpha, alphaMode)) { continue; }

            float opacity = resolveSurfaceOpacity(alpha, alphaMode);
            if (payload.role == ADV_TRACE_ROLE_SECONDARY_OPAQUE && opacity < 1.0 - EPS) { continue; }
            rayQueryConfirmIntersectionEXT(rq);

#elif ADV_RQ_SURFACE_MODE == 1
            // Exact upstream transport.rahit (ADV_PATH_ANY_HIT_DIFFUSE)
            AnyHitMaterial material =
                loadAnyHitMaterial(hitAttributes, payload.coneWidth, payload.coneSpread, false, false);
            if (!material.isCovered || material.isTransparent || material.isWater ||
                (material.isCloud && ADV_CLOUD_MODE != 1u)) {
#    if ADV_HIT_WITH_TRANSMISSION != 0
                if (!material.isCloud) { advRqAccumulateDiffuseTransmission(hitAttributes, payload); }
#    endif
                continue;
            }
            rayQueryConfirmIntersectionEXT(rq);

#elif ADV_RQ_SURFACE_MODE == 2
            // Exact upstream transport.rahit (ADV_PATH_ANY_HIT_SPECULAR)
            AnyHitMaterial material =
                loadAnyHitMaterial(hitAttributes, payload.coneWidth, payload.coneSpread, false, false);
            if (!material.isCovered || (material.isCloud && ADV_CLOUD_MODE != 1u)) { continue; }
            rayQueryConfirmIntersectionEXT(rq);

#else
            // Exact upstream secondary.rahit (ADV_RQ_SURFACE_MODE == 3)
            AnyHitMaterial material =
                loadAnyHitMaterial(hitAttributes, payload.coneWidth, payload.coneSpread, false, false);
            if (!material.isCovered || material.isTransparent || material.isWater ||
                (material.isCloud && ADV_CLOUD_MODE != 1u)) {
                continue;
            }
            rayQueryConfirmIntersectionEXT(rq);
#endif
        }
    }

    if (rayQueryGetIntersectionTypeEXT(rq, true) == gl_RayQueryCommittedIntersectionTriangleEXT) {
        uint instanceIndex = uint(rayQueryGetIntersectionInstanceCustomIndexEXT(rq, true));
        payload.hitKind = ADV_HIT_KIND_TRIANGLE;
        payload.instanceIndex = instanceIndex;
        payload.geometryBufferIndex =
            getGeometryBufferIndex(instanceIndex, uint(rayQueryGetIntersectionGeometryIndexEXT(rq, true)));
        payload.primitiveId = rayQueryGetIntersectionPrimitiveIndexEXT(rq, true);
        uint advRqSbtIndex =
            uint(rayQueryGetIntersectionInstanceShaderBindingTableRecordOffsetEXT(rq, true)) +
            uint(rayQueryGetIntersectionGeometryIndexEXT(rq, true)) + 1u;
        payload.category =
            (advRqSbtIndex < advRqHitCategories.count)
                ? ((advRqHitCategories.packed[advRqSbtIndex >> 4u] >> ((advRqSbtIndex & 15u) * 2u)) & 3u)
                : ADV_HIT_CATEGORY_DEFAULT;
        payload.hitT = rayQueryGetIntersectionTEXT(rq, true);
        payload.barycentrics = rayQueryGetIntersectionBarycentricsEXT(rq, true);
        payload.isFrontFace = rayQueryGetIntersectionFrontFaceEXT(rq, true) ? 1u : 0u;
        payload.instanceMask = loadInstanceMask(instanceIndex);
    } else {
        payload.hitKind = ADV_HIT_KIND_NONE;
        payload.hitT = 0.0;
    }
}
#endif // ADV_SCENE_HIT_GLSL

#ifdef ADV_LIGHTING_SHADOW_PAYLOAD_GLSL

void advTraceShadowRay(accelerationStructureEXT tlas,
                       uint flags,
                       uint mask,
                       vec3 origin,
                       float tMin,
                       vec3 direction,
                       float tMax,
                       inout ShadowPayload payload) {
    rayQueryEXT rq;
    rayQueryInitializeEXT(rq, tlas, advRqSanitizeFlags(flags), mask, origin, tMin, direction, tMax);
    while (rayQueryProceedEXT(rq)) {
        if (rayQueryGetIntersectionTypeEXT(rq, false) == gl_RayQueryCandidateIntersectionTriangleEXT) {
            vec2 hitAttributes = advRqLoadCandidateBuiltins(rq, origin, direction);
            if (isVistaCovered(worldUBO, advRqInstanceCustomIndex, hitAttributes)) { continue; }
            if (isShadowPayloadWaterProbe(payload)) {
                if (isAnyHitWaterProbeSurface(hitAttributes)) {
                    payload.flags |= ADV_SHADOW_FLAG_WATER_SURFACE_FOUND;
                    payload.waterSurfaceHitT = min(payload.waterSurfaceHitT, advRqHitT);
                    rayQueryConfirmIntersectionEXT(rq);
                }
                continue;
            }

            bool shouldEvaluateParallax = !shouldShadowPayloadDisableParallax(payload);
            AnyHitMaterial material = loadAnyHitMaterial(hitAttributes, 0.0, 0.0, shouldEvaluateParallax, true);
            if (!material.isCovered) { continue; }

            bool isTransmissionOnly = isShadowPayloadTransmissionOnly(payload);
            if (material.isWater) { continue; }

            if (material.isCloud) {
                if (ADV_CLOUD_MODE != 1u || isTransmissionOnly) { continue; }
                payload.transmission *= vec3(1.0 - 0.666);
                if (max(payload.transmission.r, max(payload.transmission.g, payload.transmission.b)) <= 1e-3) {
                    payload.transmission = vec3(0.0);
                    rayQueryConfirmIntersectionEXT(rq);
                    rayQueryTerminateEXT(rq);
                }
                continue;
            }

            if (material.isShadowTransparent) {
                if (advRqHitKind == gl_HitKindBackFacingTriangleEXT) { continue; }
                payload.transmission *= material.shadowTransmission;
                float maximum = max(payload.transmission.r, max(payload.transmission.g, payload.transmission.b));
                if (maximum <= 1e-3) {
                    payload.transmission = vec3(0.0);
                    rayQueryConfirmIntersectionEXT(rq);
                    rayQueryTerminateEXT(rq);
                }
                continue;
            }

            if (isTransmissionOnly) { continue; }
            if (shouldEvaluateParallax && !material.doesParallaxOcclude) { continue; }

            if ((material.instanceMask & PLAYER_MASK) != 0u) { payload.flags |= ADV_SHADOW_FLAG_DYNAMIC_BLOCKER; }
            payload.blockerHitT = min(payload.blockerHitT, advRqHitT);
            payload.transmission = vec3(0.0);
            rayQueryConfirmIntersectionEXT(rq);
            rayQueryTerminateEXT(rq);
        }
    }

    if (rayQueryGetIntersectionTypeEXT(rq, true) == gl_RayQueryCommittedIntersectionNoneEXT) {
        payload.reachedLight = 1u;
    } else {
        payload.blockerHitT = min(payload.blockerHitT, rayQueryGetIntersectionTEXT(rq, true));
        payload.reachedLight = 0u;
        payload.transmission = vec3(0.0);
    }
}

#ifdef ADV_RQ_RESTIR_SHADOW
void advTraceRestirShadowRay(accelerationStructureEXT tlas,
                             uint flags,
                             uint mask,
                             vec3 origin,
                             float tMin,
                             vec3 direction,
                             float tMax,
                             inout ShadowPayload payload) {
    rayQueryEXT rq;
    rayQueryInitializeEXT(rq, tlas, advRqSanitizeFlags(flags), mask, origin, tMin, direction, tMax);
    while (rayQueryProceedEXT(rq)) {
        if (rayQueryGetIntersectionTypeEXT(rq, false) == gl_RayQueryCandidateIntersectionTriangleEXT) {
            vec2 hitAttributes = advRqLoadCandidateBuiltins(rq, origin, direction);
            if (isVistaCovered(worldUBO, advRqInstanceCustomIndex, hitAttributes)) { continue; }
            bool shouldEvaluateParallax = !shouldShadowPayloadDisableParallax(payload);
            AnyHitMaterial material = loadAnyHitMaterial(hitAttributes, 0.0, 0.0, shouldEvaluateParallax, true);
            if (!material.isCovered) { continue; }

            if (material.isWater) {
                vec3 waterSurfacePosition = advRqWorldRayOrigin + advRqWorldRayDirection * advRqHitT;
                vec3 waterTransmission = waterSunTransmission(waterSurfacePosition, advRqWorldRayDirection, advRqHitT);
                if (any(isnan(waterTransmission)) || any(isinf(waterTransmission))) { waterTransmission = vec3(0.0); }
                payload.transmission *= clamp(waterTransmission, vec3(0.0), vec3(ADV_SHADOW_MAX_TRANSMISSION));
                float maximum = max(payload.transmission.r, max(payload.transmission.g, payload.transmission.b));
                if (maximum <= 1e-3) {
                    payload.transmission = vec3(0.0);
                    rayQueryConfirmIntersectionEXT(rq);
                    rayQueryTerminateEXT(rq);
                }
                continue;
            }

            if (material.isCloud) {
                if (ADV_CLOUD_MODE != 1u) { continue; }
                payload.transmission *= vec3(1.0 - 0.666);
                float maximum = max(payload.transmission.r, max(payload.transmission.g, payload.transmission.b));
                if (maximum <= 1e-3) {
                    payload.transmission = vec3(0.0);
                    rayQueryConfirmIntersectionEXT(rq);
                    rayQueryTerminateEXT(rq);
                }
                continue;
            }

            if (material.isShadowTransparent) {
                if (advRqHitKind == gl_HitKindBackFacingTriangleEXT) { continue; }
                payload.transmission *= material.shadowTransmission;
                float maximum = max(payload.transmission.r, max(payload.transmission.g, payload.transmission.b));
                if (maximum <= 1e-3) {
                    payload.transmission = vec3(0.0);
                    rayQueryConfirmIntersectionEXT(rq);
                    rayQueryTerminateEXT(rq);
                }
                continue;
            }

            if (shouldEvaluateParallax && !material.doesParallaxOcclude) { continue; }

            payload.blockerHitT = min(payload.blockerHitT, advRqHitT);
            payload.transmission = vec3(0.0);
            rayQueryConfirmIntersectionEXT(rq);
            rayQueryTerminateEXT(rq);
        }
    }

    if (rayQueryGetIntersectionTypeEXT(rq, true) == gl_RayQueryCommittedIntersectionNoneEXT) {
        payload.reachedLight = 1u;
    } else {
        payload.blockerHitT = min(payload.blockerHitT, rayQueryGetIntersectionTEXT(rq, true));
        payload.reachedLight = 0u;
        payload.transmission = vec3(0.0);
    }
}
#endif // ADV_RQ_RESTIR_SHADOW
#endif // ADV_LIGHTING_SHADOW_PAYLOAD_GLSL

#define ADV_RQ_CONCAT_IMPL(a, b) a##b
#define ADV_RQ_CONCAT(a, b) ADV_RQ_CONCAT_IMPL(a, b)

#if defined(ADV_RQ_RESTIR_SHADOW)
#    define advTraceRayDispatch_0(tlas, flags, mask, orig, tmin, dir, tmax) \
        advTraceRestirShadowRay(tlas, flags, mask, orig, tmin, dir, tmax, ADV_RQ_PAYLOAD_0)
#elif defined(ADV_RQ_SHADOW_ONLY)
#    define advTraceRayDispatch_0(tlas, flags, mask, orig, tmin, dir, tmax) \
        advTraceShadowRay(tlas, flags, mask, orig, tmin, dir, tmax, ADV_RQ_PAYLOAD_0)
#else
#    define advTraceRayDispatch_0(tlas, flags, mask, orig, tmin, dir, tmax) \
        advTraceSurfaceRay(tlas, flags, mask, orig, tmin, dir, tmax, ADV_RQ_PAYLOAD_0)
#endif

#ifdef ADV_RQ_PAYLOAD_1
#    define advTraceRayDispatch_1(tlas, flags, mask, orig, tmin, dir, tmax) \
        advTraceShadowRay(tlas, flags, mask, orig, tmin, dir, tmax, ADV_RQ_PAYLOAD_1)
#endif

#define traceRayEXT(tlas, flags, mask, sbtOff, sbtStride, missIdx, orig, tmin, dir, tmax, loc) \
    ADV_RQ_CONCAT(advTraceRayDispatch_, loc)(tlas, flags, mask, orig, tmin, dir, tmax)

#endif // ADV_RAYQUERY_SHIM_GLSL
