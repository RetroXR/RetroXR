#pragma once
// What turns a video's Y, U, V into R, G, B, for whichever shader does it.

namespace Xenu
{

/// BT.709 for high definition, BT.601 below: what to go by when a video does not say. By the
/// width too, for a widescreen film cut down to its picture (1280x534).
inline bool IsHighDefinition(unsigned width, unsigned height)
{
    return width >= 1280 || height > 576;
}

/// The weights of red and blue in Y.
struct YuvStandard
{
    double kr;
    double kb;
};
constexpr YuvStandard kBt601 = {0.299, 0.114};
constexpr YuvStandard kBt709 = {0.2126, 0.0722};
constexpr YuvStandard kBt2020 = {0.2627, 0.0593};

/// A row each for R, G and B: what to multiply Y, U and V by as sampled (0-1), and what to add.
inline void YuvToRgbRows(float rows[3][4], const YuvStandard &standard, bool full_range)
{
    const double kr = standard.kr;
    const double kb = standard.kb;
    const double kg = 1.0 - kr - kb;
    const double luma = full_range ? 1.0 : 255.0 / 219.0;
    const double chroma = full_range ? 1.0 : 255.0 / 224.0;
    const double black = full_range ? 0.0 : 16.0 / 255.0;
    const double middle = 128.0 / 255.0;
    const double rv = 2.0 * (1.0 - kr) * chroma;
    const double bu = 2.0 * (1.0 - kb) * chroma;
    const double u[3] = {0.0, -bu * kb / kg, bu};
    const double v[3] = {rv, -rv * kr / kg, 0.0};
    for (int i = 0; i < 3; ++i)
    {
        rows[i][0] = static_cast<float>(luma);
        rows[i][1] = static_cast<float>(u[i]);
        rows[i][2] = static_cast<float>(v[i]);
        rows[i][3] = static_cast<float>(-black * luma - middle * (u[i] + v[i]));
    }
}

} // namespace Xenu
