#pragma once

#include <openxr/openxr.h>

#include <godot_cpp/classes/open_xr_extension_wrapper.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_vector2_array.hpp>
#include <godot_cpp/variant/packed_vector3_array.hpp>
#include <godot_cpp/variant/string.hpp>

namespace Xenu
{

// XR_EXT_haptic_parametric: a controller vibration whose strength and pitch change
// over time, with sharp clicks on top. Godot's own trigger_haptic_pulse is one
// strength for one duration, and Meta ignores its frequency.
//
// Only the bridge. What an effect feels like, how the user's haptics setting
// scales it and what plays over what are GDScript (HapticEffect, HapticDriver),
// which asks is_supported() and falls back to the plain pulse without it.
//
// The engine singleton "ParametricHaptics". Main thread only.
class ParametricHaptics : public godot::OpenXRExtensionWrapper
{
    GDCLASS(ParametricHaptics, godot::OpenXRExtensionWrapper)

  public:
    // XrHapticParametricStreamFrameTypeEXT, restated for GDScript.
    enum Frame
    {
        FRAME_WHOLE = XR_HAPTIC_PARAMETRIC_STREAM_FRAME_TYPE_NONE_EXT,
        FRAME_FIRST = XR_HAPTIC_PARAMETRIC_STREAM_FRAME_TYPE_FIRST_FRAME_EXT,
        FRAME_NEXT = XR_HAPTIC_PARAMETRIC_STREAM_FRAME_TYPE_INTERMEDIATE_FRAME_EXT,
        FRAME_LAST = XR_HAPTIC_PARAMETRIC_STREAM_FRAME_TYPE_LAST_FRAME_EXT,
    };

    godot::Dictionary _get_requested_extensions(uint64_t p_xr_version) override;
    uint64_t _set_system_properties_and_get_next_pointer(void *p_next_pointer) override;
    void _on_instance_created(uint64_t p_instance) override;
    void _on_instance_destroyed() override;
    void _on_session_created(uint64_t p_session) override;
    void _on_session_destroyed() override;

    // The runtime has the extension, this headset can do it, and a session is up.
    bool is_supported() const;

    // Points are (seconds from the start of the effect, 0-1); a transient is
    // (seconds, strength 0-1, sharpness 0-1). Returns the XrResult: below 0 failed,
    // and nothing that was playing is disturbed then.
    int play(const godot::String &p_action, const godot::String &p_hand, const godot::PackedVector2Array &p_amplitude,
             const godot::PackedVector2Array &p_frequency, const godot::PackedVector3Array &p_transients,
             Frame p_frame);

    int stop(const godot::String &p_action, const godot::String &p_hand);

    // {ideal_interval, minimum_first_frame} in seconds and {min_hz, max_hz}; a 0 is
    // the runtime not saying. Empty when it cannot be asked.
    godot::Dictionary get_properties(const godot::String &p_action, const godot::String &p_hand);

    godot::String result_name(int p_result);

  protected:
    static void _bind_methods();

  private:
    bool ActionInfo(const godot::String &p_action, const godot::String &p_hand, XrHapticActionInfo &r_info);

    // Written by the engine through the pointer _get_requested_extensions hands it.
    bool m_enabled = false;
    XrSystemHapticParametricPropertiesEXT m_system{XR_TYPE_SYSTEM_HAPTIC_PARAMETRIC_PROPERTIES_EXT, nullptr, XR_FALSE};
    XrInstance m_instance = XR_NULL_HANDLE;
    XrSession m_session = XR_NULL_HANDLE;

    PFN_xrStringToPath m_string_to_path = nullptr;
    PFN_xrApplyHapticFeedback m_apply = nullptr;
    PFN_xrStopHapticFeedback m_stop = nullptr;
    PFN_xrHapticParametricGetPropertiesEXT m_get_properties = nullptr;
};

}

VARIANT_ENUM_CAST(Xenu::ParametricHaptics::Frame);
