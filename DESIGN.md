---
version: alpha
name: Vestiaire Collective
description: A refined luxury resale system balancing editorial serif elegance with restrained utility.
colors:
  primary: "#1e1e1e"
  secondary: "#6b6b6b"
  tertiary: "#db2124"
  neutral: "#ffffff"
  surface: "#f5f5f2"
  on-surface: "#1e1e1e"
  error: "#db2124"
  border: "#e5e7eb"
  muted: "#f1f1ee"
typography:
  headline-display:
    fontFamily: "Albra-Regular"
    fontSize: "40px"
    fontWeight: 400
    lineHeight: "46px"
    letterSpacing: "0px"
  headline-lg:
    fontFamily: "Albra-Regular"
    fontSize: "32px"
    fontWeight: 400
    lineHeight: "38px"
    letterSpacing: "0px"
  headline-md:
    fontFamily: "Albra-Regular"
    fontSize: "28px"
    fontWeight: 400
    lineHeight: "34px"
    letterSpacing: "0px"
  headline-sm:
    fontFamily: "HelveticaNowText"
    fontSize: "24px"
    fontWeight: 400
    lineHeight: "29px"
    letterSpacing: "0px"
  body-lg:
    fontFamily: "HelveticaNowText"
    fontSize: "18px"
    fontWeight: 400
    lineHeight: "27px"
    letterSpacing: "0px"
  body-md:
    fontFamily: "HelveticaNowText"
    fontSize: "16px"
    fontWeight: 400
    lineHeight: "24px"
    letterSpacing: "0px"
  body-sm:
    fontFamily: "HelveticaNowText"
    fontSize: "14px"
    fontWeight: 400
    lineHeight: "20px"
    letterSpacing: "0px"
  label-lg:
    fontFamily: "HelveticaNowText"
    fontSize: "16px"
    fontWeight: 500
    lineHeight: "24px"
    letterSpacing: "0px"
  label-md:
    fontFamily: "HelveticaNowText"
    fontSize: "14px"
    fontWeight: 500
    lineHeight: "20px"
    letterSpacing: "0px"
  label-sm:
    fontFamily: "HelveticaNowText"
    fontSize: "12px"
    fontWeight: 500
    lineHeight: "16px"
    letterSpacing: "0px"
  caption:
    fontFamily: "HelveticaNowText"
    fontSize: "12px"
    fontWeight: 400
    lineHeight: "16px"
    letterSpacing: "0px"
rounded:
  none: 0px
  sm: 4px
  md: 8px
  lg: 24px
  xl: 32px
  full: 9999px
spacing:
  xs: 2px
  sm: 10px
  md: 20px
  lg: 24px
  xl: 38px
components:
  button-primary:
    backgroundColor: "{colors.primary}"
    textColor: "{colors.neutral}"
    typography: "{typography.label-md}"
    rounded: "{rounded.lg}"
    padding: "12px 24px"
    height: "48px"
  button-primary-hover:
    backgroundColor: "{colors.tertiary}"
    textColor: "{colors.neutral}"
    rounded: "{rounded.lg}"
  button-secondary:
    backgroundColor: "{colors.neutral}"
    textColor: "{colors.primary}"
    typography: "{typography.label-md}"
    rounded: "{rounded.lg}"
    padding: "12px 24px"
    height: "48px"
  button-link:
    backgroundColor: "{colors.neutral}"
    textColor: "{colors.primary}"
    typography: "{typography.body-md}"
    rounded: "{rounded.none}"
    padding: "0px"
  card:
    backgroundColor: "{colors.neutral}"
    textColor: "{colors.on-surface}"
    rounded: "{rounded.md}"
    padding: "16px"
  input:
    backgroundColor: "{colors.neutral}"
    textColor: "{colors.on-surface}"
    typography: "{typography.body-md}"
    rounded: "{rounded.full}"
    padding: "12px 16px"
    height: "48px"
  banner:
    backgroundColor: "{colors.muted}"
    textColor: "{colors.on-surface}"
    rounded: "{rounded.none}"
    padding: "24px"
  modal:
    backgroundColor: "{colors.neutral}"
    textColor: "{colors.on-surface}"
    rounded: "{rounded.none}"
    padding: "32px"
---

# Vestiaire Collective

## Overview
Vestiaire Collective feels premium, editorial, and quietly functional. The interface is aimed at fashion-conscious shoppers who expect trust, clarity, and a touch of luxury rather than playful decoration. Overall density is moderate: structured navigation and product grids are balanced by generous whitespace and large imagery.

## Colors
- **Primary (#1e1e1e):** A deep near-black used for main text, logos, and high-contrast interactive elements. It anchors the brand with a sophisticated, luxury-retail feel.
- **Secondary (#6b6b6b):** A muted graphite gray for supporting text, utility copy, and less prominent navigation states.
- **Tertiary (#db2124):** A vivid sale red used sparingly for promotional emphasis, especially limited-time offers and active sale links.
- **Neutral (#ffffff):** The dominant surface color for pages, cards, modals, and most content containers. It keeps the layout bright and gallery-like.
- **Surface (#f5f5f2):** A soft off-white background tone that can support sections or overlays without creating harsh contrast.
- **On-surface (#1e1e1e):** The default readable text color on light backgrounds, matching the primary ink tone.
- **Border (#e5e7eb):** A light neutral border for cards and delineation between interface regions.
- **Muted (#f1f1ee):** A pale warm gray suitable for promotional banners and subtle section fills.

## Typography
The system blends two families: **Albra-Regular** for editorial headlines and **HelveticaNowText** for everything functional. Headings are elegant and restrained, with serif treatments reserved for larger statements like hero lines, section titles, and campaign messaging. Body copy and labels use Helvetica Now Text in regular and medium weights for clarity and a modern retail utility feel.

Headlines should stay calm and spacious, with no heavy tracking or decorative casing. Labels and navigation are typically sentence case, not all caps, which keeps the interface approachable and contemporary. The overall rhythm should preserve the contrast between luxury editorial moments and practical shopping tasks.

## Layout
The layout is built around a wide, centered desktop container with clear horizontal bands for announcement, header, navigation, promo banner, hero, and product grid sections. Spacing is structured but not overly compressed, using a small set of consistent increments: 2px, 10px, 20px, 24px, and 38px. Section padding should feel generous, especially around hero content and product collections, to preserve the premium editorial tone.

Navigation is linear and horizontally distributed, while content blocks like banners and cards align to a tidy column structure. Use strong left-to-right reading order and maintain comfortable gutters so imagery can breathe. The design favors stable fixed-width presentation over fluidly dense dashboards.

## Elevation & Depth
The interface is predominantly flat, relying on contrast, spacing, and thin borders rather than dramatic shadowing. Depth is introduced selectively through modal overlays, white cards, and occasional subtle border separation. The primary shadow language is minimal, with only soft, restrained shadowing when needed; most hierarchy comes from scale and tone rather than elevation.

Promotional banners and overlays should stand apart through background tint and framing, not heavy blur or floating effects. Modal panels use a clean white plane that interrupts the page clearly without feeling ornate.

## Shapes
The shape language is restrained and refined. Most surfaces are rectangular with modest radii, while larger interactive controls like pills and search fields feel gently rounded. The strongest rounding appears in the input treatment and action buttons, creating a polished retail softness without becoming playful.

Cards use subtle corners, and modal/content panels remain mostly square to keep the editorial tone crisp. Overall, the geometry should feel tailored, composed, and lightly softened.

## Components
Buttons are the most visible interactive controls and should remain simple and high-contrast. The primary button (`button-primary`) uses a dark fill with white text, medium-weight label typography, and a pill-like radius for a premium action such as “Continue” or “Sell an item.” Secondary buttons (`button-secondary`) can invert or echo the primary structure for lighter emphasis, while link buttons (`button-link`) should remain text-only and understated.

Cards (`card`) are white, bordered, and lightly padded. They should contain product imagery or preference options without additional decorative chrome. Keep shadows off unless a component truly needs separation from the background.

Inputs (`input`) should be wide, rounded, and comfortable to scan. The search bar style favors a pill shape, muted borderless or very subtle-border treatment, and enough horizontal padding to support icons and placeholder text. Maintain a clean, frictionless feel for search and form entry.

Banners (`banner`) are rectangular, softly tinted promotional blocks with clear copy hierarchy and minimal ornamentation. They should support short urgency-driven messages and small utility icons without competing with the main content.

Modals (`modal`) should use a white surface, square or nearly square corners, and generous internal padding. Keep the interaction focused: title, supporting text, selectable options, then a strong primary action. Avoid complex nested controls inside the modal unless necessary.

## Do's and Don'ts
- Do keep the editorial serif style for major headings and campaign moments.
- Do use Helvetica Now Text for navigation, body copy, labels, and system messaging.
- Do preserve generous whitespace around hero banners, modals, and product grids.
- Do make promotional red (`#db2124`) a sparing accent, not a global UI color.
- Don't add heavy shadows, glossy effects, or glassmorphism.
- Don't over-round cards or containers; keep the geometry tailored and mostly rectilinear.
- Don't use all-caps navigation or aggressive letter spacing.
- Don't let utility components compete visually with product imagery or editorial headlines.