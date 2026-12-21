#include "core/all_extern.hpp"
#include "nvsdk_ngx_vk.h"

extern "C" {

NVSDK_NGX_Result NVSDK_NGX_VULKAN_Init(unsigned long long, const wchar_t*, VkInstance, VkPhysicalDevice, VkDevice,
    PFN_vkGetInstanceProcAddr, PFN_vkGetDeviceProcAddr, const NVSDK_NGX_FeatureCommonInfo*, NVSDK_NGX_Version) {
    return NVSDK_NGX_Result_FAIL_FeatureNotSupported;
}

NVSDK_NGX_Result NVSDK_NGX_VULKAN_Init_with_ProjectID(const char*, NVSDK_NGX_EngineType, const char*, const wchar_t*,
    VkInstance, VkPhysicalDevice, VkDevice, PFN_vkGetInstanceProcAddr, PFN_vkGetDeviceProcAddr,
    const NVSDK_NGX_FeatureCommonInfo*, NVSDK_NGX_Version) {
    return NVSDK_NGX_Result_FAIL_FeatureNotSupported;
}

NVSDK_NGX_Result NVSDK_NGX_VULKAN_Shutdown1(VkDevice) {
    return NVSDK_NGX_Result_Success;
}

NVSDK_NGX_Result NVSDK_NGX_VULKAN_GetCapabilityParameters(NVSDK_NGX_Parameter** OutParameters) {
    if (OutParameters) *OutParameters = nullptr;
    return NVSDK_NGX_Result_FAIL_FeatureNotSupported;
}

NVSDK_NGX_Result NVSDK_NGX_VULKAN_AllocateParameters(NVSDK_NGX_Parameter** OutParameters) {
    if (OutParameters) *OutParameters = nullptr;
    return NVSDK_NGX_Result_FAIL_FeatureNotSupported;
}

NVSDK_NGX_Result NVSDK_NGX_VULKAN_DestroyParameters(NVSDK_NGX_Parameter*) {
    return NVSDK_NGX_Result_Success;
}

NVSDK_NGX_Result NVSDK_NGX_VULKAN_GetFeatureInstanceExtensionRequirements(
    const NVSDK_NGX_FeatureDiscoveryInfo*, uint32_t* OutExtensionCount, VkExtensionProperties** OutExtensionProperties) {
    if (OutExtensionCount) *OutExtensionCount = 0;
    if (OutExtensionProperties) *OutExtensionProperties = nullptr;
    return NVSDK_NGX_Result_FAIL_FeatureNotSupported;
}

NVSDK_NGX_Result NVSDK_NGX_VULKAN_GetFeatureDeviceExtensionRequirements(
    VkInstance, VkPhysicalDevice, const NVSDK_NGX_FeatureDiscoveryInfo*,
    uint32_t* OutExtensionCount, VkExtensionProperties** OutExtensionProperties) {
    if (OutExtensionCount) *OutExtensionCount = 0;
    if (OutExtensionProperties) *OutExtensionProperties = nullptr;
    return NVSDK_NGX_Result_FAIL_FeatureNotSupported;
}

NVSDK_NGX_Result NVSDK_NGX_VULKAN_GetFeatureRequirements(
    VkInstance, VkPhysicalDevice, const NVSDK_NGX_FeatureDiscoveryInfo*, NVSDK_NGX_FeatureRequirement*) {
    return NVSDK_NGX_Result_FAIL_FeatureNotSupported;
}

NVSDK_NGX_Result NVSDK_NGX_VULKAN_CreateFeature(VkCommandBuffer, NVSDK_NGX_Feature, NVSDK_NGX_Parameter*, NVSDK_NGX_Handle** OutHandle) {
    if (OutHandle) *OutHandle = nullptr;
    return NVSDK_NGX_Result_FAIL_FeatureNotSupported;
}

NVSDK_NGX_Result NVSDK_NGX_VULKAN_CreateFeature1(VkDevice, VkCommandBuffer, NVSDK_NGX_Feature, NVSDK_NGX_Parameter*, NVSDK_NGX_Handle** OutHandle) {
    if (OutHandle) *OutHandle = nullptr;
    return NVSDK_NGX_Result_FAIL_FeatureNotSupported;
}

NVSDK_NGX_Result NVSDK_NGX_VULKAN_ReleaseFeature(NVSDK_NGX_Handle*) {
    return NVSDK_NGX_Result_Success;
}

NVSDK_NGX_Result NVSDK_NGX_VULKAN_EvaluateFeature(VkCommandBuffer, const NVSDK_NGX_Handle*, const NVSDK_NGX_Parameter*, PFN_NVSDK_NGX_ProgressCallback) {
    return NVSDK_NGX_Result_FAIL_FeatureNotSupported;
}

NVSDK_NGX_Result NVSDK_NGX_VULKAN_GetScratchBufferSize(NVSDK_NGX_Feature, const NVSDK_NGX_Parameter*, size_t* OutSizeInBytes) {
    if (OutSizeInBytes) *OutSizeInBytes = 0;
    return NVSDK_NGX_Result_FAIL_FeatureNotSupported;
}

NVSDK_NGX_Result NVSDK_NGX_VULKAN_GetFeatureDeviceExtensionRequirements_Ext(
    VkInstance, VkPhysicalDevice, const NVSDK_NGX_FeatureDiscoveryInfo*,
    uint32_t* OutExtensionCount, VkExtensionProperties** OutExtensionProperties) {
    if (OutExtensionCount) *OutExtensionCount = 0;
    if (OutExtensionProperties) *OutExtensionProperties = nullptr;
    return NVSDK_NGX_Result_FAIL_FeatureNotSupported;
}

} // extern "C"

#include <dlfcn.h>

extern "C" {

const wchar_t* NVSDK_CONV GetNGXResultAsString(NVSDK_NGX_Result) {
    return L"NVSDK_NGX_Result_FAIL_FeatureNotSupported";
}

NVSDK_NGX_Result NVSDK_CONV NVSDK_NGX_VULKAN_EvaluateFeature_C(
    VkCommandBuffer, const NVSDK_NGX_Handle*, const NVSDK_NGX_Parameter*, PFN_NVSDK_NGX_ProgressCallback_C) {
    return NVSDK_NGX_Result_FAIL_FeatureNotSupported;
}

void NVSDK_CONV NVSDK_NGX_Parameter_SetULL(NVSDK_NGX_Parameter*, const char*, unsigned long long) {}
void NVSDK_CONV NVSDK_NGX_Parameter_SetF(NVSDK_NGX_Parameter*, const char*, float) {}
void NVSDK_CONV NVSDK_NGX_Parameter_SetD(NVSDK_NGX_Parameter*, const char*, double) {}
void NVSDK_CONV NVSDK_NGX_Parameter_SetUI(NVSDK_NGX_Parameter*, const char*, unsigned int) {}
void NVSDK_CONV NVSDK_NGX_Parameter_SetI(NVSDK_NGX_Parameter*, const char*, int) {}
void NVSDK_CONV NVSDK_NGX_Parameter_SetVoidPointer(NVSDK_NGX_Parameter*, const char*, void*) {}

NVSDK_NGX_Result NVSDK_CONV NVSDK_NGX_Parameter_GetULL(NVSDK_NGX_Parameter*, const char*, unsigned long long* OutValue) {
    if (OutValue) *OutValue = 0;
    return NVSDK_NGX_Result_FAIL_FeatureNotSupported;
}
NVSDK_NGX_Result NVSDK_CONV NVSDK_NGX_Parameter_GetF(NVSDK_NGX_Parameter*, const char*, float* OutValue) {
    if (OutValue) *OutValue = 0.0f;
    return NVSDK_NGX_Result_FAIL_FeatureNotSupported;
}
NVSDK_NGX_Result NVSDK_CONV NVSDK_NGX_Parameter_GetD(NVSDK_NGX_Parameter*, const char*, double* OutValue) {
    if (OutValue) *OutValue = 0.0;
    return NVSDK_NGX_Result_FAIL_FeatureNotSupported;
}
NVSDK_NGX_Result NVSDK_CONV NVSDK_NGX_Parameter_GetUI(NVSDK_NGX_Parameter*, const char*, unsigned int* OutValue) {
    if (OutValue) *OutValue = 0;
    return NVSDK_NGX_Result_FAIL_FeatureNotSupported;
}
NVSDK_NGX_Result NVSDK_CONV NVSDK_NGX_Parameter_GetI(NVSDK_NGX_Parameter*, const char*, int* OutValue) {
    if (OutValue) *OutValue = 0;
    return NVSDK_NGX_Result_FAIL_FeatureNotSupported;
}
NVSDK_NGX_Result NVSDK_CONV NVSDK_NGX_Parameter_GetVoidPointer(NVSDK_NGX_Parameter*, const char*, void** OutValue) {
    if (OutValue) *OutValue = nullptr;
    return NVSDK_NGX_Result_FAIL_FeatureNotSupported;
}

void glfwWindowHint(int hint, int value) {
    using Fn = void (*)(int, int);
    static Fn fn = reinterpret_cast<Fn>(dlsym(RTLD_NEXT, "glfwWindowHint"));
    if (fn) fn(hint, value);
}

GLFWwindow* glfwCreateWindow(int width, int height, const char* title, GLFWmonitor* monitor, GLFWwindow* share) {
    using Fn = GLFWwindow* (*)(int, int, const char*, GLFWmonitor*, GLFWwindow*);
    static Fn fn = reinterpret_cast<Fn>(dlsym(RTLD_NEXT, "glfwCreateWindow"));
    if (fn) return fn(width, height, title, monitor, share);
    return nullptr;
}

} // extern "C"

namespace glslang {
class TShader {
  public:
    void setHlslIoMapping(bool);
};
void TShader::setHlslIoMapping(bool) {}
} // namespace glslang
