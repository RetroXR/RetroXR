#include "ParametricHaptics.hpp"

#include <godot_cpp/classes/open_xrapi_extension.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/utility_functions.hpp>

#include <algorithm>
#include <cmath>
#include <vector>

using namespace godot;

namespace Xenu
{

namespace
{

XrDuration Nanoseconds(double p_seconds)
{
    return static_cast<XrDuration>(std::llround(std::max(0.0, p_seconds) * 1e9));
}

std::vector<XrHapticParametricPointEXT> Points(const PackedVector2Array &p_points)
{
    std::vector<XrHapticParametricPointEXT> out;
    out.reserve(p_points.size());
    for (int64_t i = 0; i < p_points.size(); ++i)
    {
        out.push_back({Nanoseconds(p_points[i].x), std::clamp(static_cast<float>(p_points[i].y), 0.0f, 1.0f)});
    }
    return out;
}

template <typename T> bool Load(const Ref<OpenXRAPIExtension> &p_api, const char *p_name, T &r_function)
{
    r_function = reinterpret_cast<T>(p_api->get_instance_proc_addr(p_name));
    if (r_function == nullptr)
    {
        UtilityFunctions::push_warning("[Haptics] the OpenXR runtime has no ", p_name);
    }
    return r_function != nullptr;
}

}

Dictionary ParametricHaptics::_get_requested_extensions(uint64_t)
{
    Dictionary wanted;
    wanted[XR_EXT_HAPTIC_PARAMETRIC_EXTENSION_NAME] = reinterpret_cast<uint64_t>(&m_enabled);
    return wanted;
}

uint64_t ParametricHaptics::_set_system_properties_and_get_next_pointer(void *p_next_pointer)
{
    if (!m_enabled)
    {
        return reinterpret_cast<uint64_t>(p_next_pointer);
    }
    m_system.next = p_next_pointer;
    return reinterpret_cast<uint64_t>(&m_system);
}

void ParametricHaptics::_on_instance_created(uint64_t p_instance)
{
    m_instance = reinterpret_cast<XrInstance>(p_instance);
    if (!m_enabled)
    {
        UtilityFunctions::print("[Haptics] no XR_EXT_haptic_parametric on this runtime: plain pulses");
        return;
    }
    const Ref<OpenXRAPIExtension> api = get_openxr_api();
    const bool loaded = api.is_valid() && Load(api, "xrStringToPath", m_string_to_path) &&
                        Load(api, "xrApplyHapticFeedback", m_apply) && Load(api, "xrStopHapticFeedback", m_stop) &&
                        Load(api, "xrHapticParametricGetPropertiesEXT", m_get_properties);
    if (!loaded)
    {
        m_enabled = false;
    }
}

void ParametricHaptics::_on_instance_destroyed()
{
    m_enabled = false;
    m_system.supportsParametricHaptics = XR_FALSE;
    m_instance = XR_NULL_HANDLE;
    m_session = XR_NULL_HANDLE;
    m_string_to_path = nullptr;
    m_apply = nullptr;
    m_stop = nullptr;
    m_get_properties = nullptr;
}

void ParametricHaptics::_on_session_created(uint64_t p_session)
{
    m_session = reinterpret_cast<XrSession>(p_session);
    if (m_enabled)
    {
        UtilityFunctions::print("[Haptics] parametric haptics: the headset says ",
                                m_system.supportsParametricHaptics ? "yes" : "no, plain pulses");
    }
}

void ParametricHaptics::_on_session_destroyed()
{
    m_session = XR_NULL_HANDLE;
}

bool ParametricHaptics::is_supported() const
{
    return m_enabled && m_system.supportsParametricHaptics && m_session != XR_NULL_HANDLE;
}

bool ParametricHaptics::ActionInfo(const String &p_action, const String &p_hand, XrHapticActionInfo &r_info)
{
    const Ref<OpenXRAPIExtension> api = get_openxr_api();
    if (api.is_null())
    {
        return false;
    }
    const RID action = api->find_action(p_action, RID());
    if (!action.is_valid())
    {
        return false;
    }
    r_info = {XR_TYPE_HAPTIC_ACTION_INFO, nullptr, reinterpret_cast<XrAction>(api->action_get_handle(action)),
              XR_NULL_PATH};
    return r_info.action != XR_NULL_HANDLE &&
           XR_SUCCEEDED(m_string_to_path(m_instance, p_hand.utf8().get_data(), &r_info.subactionPath));
}

int ParametricHaptics::play(const String &p_action, const String &p_hand, const PackedVector2Array &p_amplitude,
                            const PackedVector2Array &p_frequency, const PackedVector3Array &p_transients,
                            Frame p_frame)
{
    if (!is_supported())
    {
        return XR_ERROR_FEATURE_UNSUPPORTED;
    }
    XrHapticActionInfo info;
    if (!ActionInfo(p_action, p_hand, info))
    {
        return XR_ERROR_PATH_UNSUPPORTED;
    }

    const std::vector<XrHapticParametricPointEXT> amplitude = Points(p_amplitude);
    const std::vector<XrHapticParametricPointEXT> frequency = Points(p_frequency);
    std::vector<XrHapticParametricTransientEXT> transients;
    transients.reserve(p_transients.size());
    for (int64_t i = 0; i < p_transients.size(); ++i)
    {
        transients.push_back({Nanoseconds(p_transients[i].x),
                              std::clamp(static_cast<float>(p_transients[i].y), 0.0f, 1.0f),
                              std::clamp(static_cast<float>(p_transients[i].z), 0.0f, 1.0f)});
    }

    XrHapticParametricVibrationEXT vibration{XR_TYPE_HAPTIC_PARAMETRIC_VIBRATION_EXT};
    vibration.amplitudePointCount = static_cast<uint32_t>(amplitude.size());
    vibration.amplitudePoints = amplitude.data();
    vibration.frequencyPointCount = static_cast<uint32_t>(frequency.size());
    vibration.frequencyPoints = frequency.empty() ? nullptr : frequency.data();
    vibration.transientCount = static_cast<uint32_t>(transients.size());
    vibration.transients = transients.empty() ? nullptr : transients.data();
    vibration.minFrequencyHz = XR_FREQUENCY_UNSPECIFIED;
    vibration.maxFrequencyHz = XR_FREQUENCY_UNSPECIFIED;
    vibration.streamFrameType = static_cast<XrHapticParametricStreamFrameTypeEXT>(p_frame);
    return m_apply(m_session, &info, reinterpret_cast<const XrHapticBaseHeader *>(&vibration));
}

int ParametricHaptics::stop(const String &p_action, const String &p_hand)
{
    if (!is_supported())
    {
        return XR_ERROR_FEATURE_UNSUPPORTED;
    }
    XrHapticActionInfo info;
    if (!ActionInfo(p_action, p_hand, info))
    {
        return XR_ERROR_PATH_UNSUPPORTED;
    }
    return m_stop(m_session, &info);
}

Dictionary ParametricHaptics::get_properties(const String &p_action, const String &p_hand)
{
    Dictionary out;
    XrHapticActionInfo info;
    if (!is_supported() || !ActionInfo(p_action, p_hand, info))
    {
        return out;
    }
    XrHapticParametricPropertiesEXT properties{XR_TYPE_HAPTIC_PARAMETRIC_PROPERTIES_EXT};
    const XrResult result = m_get_properties(m_session, &info, &properties);
    if (XR_FAILED(result))
    {
        UtilityFunctions::print("[Haptics] no properties for ", p_hand, ": ", result_name(result));
        return out;
    }
    out["ideal_interval"] = static_cast<double>(properties.idealFrameSubmissionRate) * 1e-9;
    out["minimum_first_frame"] = static_cast<double>(properties.minimumFirstFrameDuration) * 1e-9;
    out["min_hz"] = properties.minFrequencyHz;
    out["max_hz"] = properties.maxFrequencyHz;
    return out;
}

String ParametricHaptics::result_name(int p_result)
{
    const Ref<OpenXRAPIExtension> api = get_openxr_api();
    return api.is_valid() && m_instance != XR_NULL_HANDLE ? api->get_error_string(p_result)
                                                          : String::num_int64(p_result);
}

void ParametricHaptics::_bind_methods()
{
    ClassDB::bind_method(D_METHOD("is_supported"), &ParametricHaptics::is_supported);
    ClassDB::bind_method(D_METHOD("play", "action", "hand", "amplitude", "frequency", "transients", "frame"),
                         &ParametricHaptics::play);
    ClassDB::bind_method(D_METHOD("stop", "action", "hand"), &ParametricHaptics::stop);
    ClassDB::bind_method(D_METHOD("get_properties", "action", "hand"), &ParametricHaptics::get_properties);
    ClassDB::bind_method(D_METHOD("result_name", "result"), &ParametricHaptics::result_name);

    BIND_ENUM_CONSTANT(FRAME_WHOLE);
    BIND_ENUM_CONSTANT(FRAME_FIRST);
    BIND_ENUM_CONSTANT(FRAME_NEXT);
    BIND_ENUM_CONSTANT(FRAME_LAST);
}

}
