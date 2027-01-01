import QtQuick
import qs.Common
import qs.Modules.Plugins
import qs.DCommon.Widgets

PluginSettings {
    id: root
    pluginId: "m3PlayerWidget"

    SelectionSetting {
        settingKey: "widgetShape"
        label: I18n.tr("Widget Shape")
        description: I18n.tr("Choose the Material 3 silhouette for the album cover")
        options: [
            { label: "Circle", value: "circle" },
            { label: "Squircle", value: "squircle" },
            { label: "Rounded square", value: "rounded_square" },
            { label: "Square", value: "square" },
            { label: "Hexagon", value: "hexagon" },
            { label: "Cookie (M3 9-sided)", value: "cookie" },
            { label: "Clover (M3 4-leaf)", value: "clover" },
            { label: "Dynamic (Rhythm M3)", value: "dynamic" }
        ]
        defaultValue: "circle"
    }

    ToggleSetting {
        settingKey: "rotateCookie"
        label: I18n.tr("Rotate Cookie Shape")
        description: I18n.tr("Smoothly spin the album cover frame when shape is set to Cookie while music plays")
        defaultValue: true
    }

    SliderSetting {
        settingKey: "coverOpacity"
        label: I18n.tr("Cover Opacity")
        description: I18n.tr("Opacity of the album cover (no blur)")
        defaultValue: 100
        minimum: 0
        maximum: 100
        unit: "%"
    }

    SliderSetting {
        settingKey: "buttonOpacity"
        label: I18n.tr("Buttons Opacity")
        description: I18n.tr("Opacity of the play/pause button and rhythm indicator backgrounds")
        defaultValue: 100
        minimum: 0
        maximum: 100
        unit: "%"
    }

    ToggleSetting {
        settingKey: "useSystemBlur"
        label: I18n.tr("Use System Blur")
        description: I18n.tr("Blur the wallpaper and cover behind the play/pause button and rhythm indicator when system blur is enabled in Dux Shell")
        defaultValue: false
    }

    SelectionSetting {
        settingKey: "buttonColorMode"
        label: I18n.tr("Buttons Color Theme")
        description: I18n.tr("Color source for the play/pause button and rhythm indicator")
        options: [
            { label: I18n.tr("System Theme (Material You)"), value: "system" },
            { label: I18n.tr("Album Art (Soft Container)"), value: "media_container" },
            { label: I18n.tr("Album Art (Vibrant Accent)"), value: "media" },
            { label: I18n.tr("Custom Color"), value: "custom" }
        ]
        defaultValue: "system"
    }

    ColorSetting {
        settingKey: "customButtonColor"
        label: I18n.tr("Custom Button Color")
        description: I18n.tr("Background color for the play/pause button when set to Custom Color")
        defaultValue: "#D8E2FF"
    }

    ColorSetting {
        settingKey: "customIconColor"
        label: I18n.tr("Custom Icon Color")
        description: I18n.tr("Icon color for the play/pause button when set to Custom Color")
        defaultValue: "#2E476E"
    }

    SliderSetting {
        settingKey: "iconCornerRadius"
        label: I18n.tr("Icon Corner Radius")
        description: I18n.tr("Rounding of the play and pause icon corners")
        defaultValue: 65
        minimum: 0
        maximum: 100
        unit: "%"
    }

    ToggleSetting {
        settingKey: "showBeatBadge"
        label: I18n.tr("Show Rhythm Indicator")
        description: I18n.tr("Show the top-right circle with morphing Material 3 shapes reacting to the beat (hidden automatically in Dynamic shape mode)")
        defaultValue: true
    }

    StringSetting {
        id: clickCommandSetting
        settingKey: "clickCommand"
        label: I18n.tr("Click Action Command")
        description: I18n.tr("Shell command executed when clicking the album cover (leave empty to disable)")
        defaultValue: "dms ipc call dash toggle media"
    }

    DButton {
        variant: "tonal"
        iconName: "restart_alt"
        text: I18n.tr("Reset to Default")
        visible: clickCommandSetting.value !== clickCommandSetting.defaultValue
        onClicked: {
            root.saveValue("clickCommand", clickCommandSetting.defaultValue);
            clickCommandSetting.loadValue();
        }
    }

    ToggleSetting {
        settingKey: "hideWhenIdle"
        label: I18n.tr("Hide When Idle")
        description: I18n.tr("Hide the widget when no MPRIS player is active")
        defaultValue: false
    }
}
