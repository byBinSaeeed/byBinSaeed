//! byBinSaeed: the name and version this fork shows to the player.
//!
//! byBinSaeed is a fork of Darner (GPL-3.0-or-later). The fork keeps every
//! upstream credit (`CREDITS.md`, the README's Credits section) and the
//! licence; only what the player sees is named for the fork: the window's
//! caption, `--version`, the build label on the F3 panel and in the logs,
//! and the executable's file name (`byBinSaeed.exe`, a copy of the build's
//! `darner.exe`). Internal names stay upstream's (`darner-*` crates, the
//! `DARNER_*` switches, `%LOCALAPPDATA%\darner`), so settings, saves and
//! shader caches carry over and upstream changes still merge.

/// The product's name.
pub const NAME: &str = "byBinSaeed";

/// The fork's version.
pub const VERSION: &str = "v0.1.0-alpha";

/// The credit line under the F3 panel and in the F1 menu's footer.
pub const COPYRIGHT: &str = "\u{a9} 2026 byBinSaeed";

/// The upstream credit beside it (the licence requires it stays).
pub const BASED_ON: &str = "based on Darner \u{b7} GPL-3.0";

/// The upstream release this version stands on.
pub const UPSTREAM: &str = "Darner 2026.12.03.02";

/// `--version`'s text (clap prints the command's name before it).
pub const VERSION_LINE: &str = "v0.1.0-alpha (based on Darner 2026.12.03.02, GPL-3.0-or-later)";

/// The caption given to the title's top-level window, from
/// `DARNER_WINDOW_TITLE`: unset or empty, [`NAME`]; `0`, the title's own
/// caption (`None`); anything else, that text.
pub fn window_title() -> Option<String> {
    window_title_of(std::env::var("DARNER_WINDOW_TITLE").ok().as_deref())
}

fn window_title_of(setting: Option<&str>) -> Option<String> {
    match setting.map(str::trim) {
        None | Some("") => Some(NAME.to_owned()),
        Some("0") => None,
        Some(text) => Some(text.to_owned()),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn window_title_is_the_product_unless_told_otherwise() {
        assert_eq!(window_title_of(None).as_deref(), Some("byBinSaeed"));
        assert_eq!(window_title_of(Some("  ")).as_deref(), Some("byBinSaeed"));
        assert_eq!(window_title_of(Some("0")), None);
        assert_eq!(window_title_of(Some("My game")).as_deref(), Some("My game"));
    }

    #[test]
    fn version_line_names_the_version_and_the_upstream() {
        assert!(VERSION_LINE.starts_with(VERSION));
        assert!(VERSION_LINE.contains(UPSTREAM));
        assert!(VERSION_LINE.contains("GPL-3.0-or-later"));
    }
}
