#  WOB2027 by MooreaTV <moorea@ymail.com> (c) 2025-2026 All rights reserved
#  Open Source Software licensed under GPLv3 - No Warranty
#  (contact the author if you need a different license)
#
#  The GNU General Public License does not permit incorporating this work
#  into proprietary programs.
#
#  Releases detail/changes are on https://github.com/WowOpenBox/WowOpenBox/releases
#
# This script needs the Tcl/Tk 9 .exe. An older .exe runs it after an update or when it's next to it: tell the user
# to get the new .exe, set the file aside (and restore the previous one), and keep running the old version.
if {![package vsatisfies [package provide Tcl] 9-]} {
    # sourced by CheckForUpdates (same detection as further below)
    set wobUpdateFrame {}
    catch {set wobUpdateFrame [info frame -1]}
    apply {{caller} {
        set script [file normalize [info script]]
        set update [expr {[dict exists $caller proc] && [dict get $caller proc] eq "::CheckForUpdates"}]
        catch {file rename -force $script $script.needs-new-exe}
        set backups [glob -nocomplain $script.*.bak]
        if {[llength $backups] == 1} {
            catch {file rename [lindex $backups 0] $script}
        }
        set ans [tk_messageBox -type yesno -icon warning -title "WOB2027: new .exe needed" \
            -message "This WOB2027 update needs the new WOB2027 .exe (Tcl/Tk 9).\n\nDownload and extract the latest WOB2027 zip (Help menu: Get the newest binary release), your current version keeps running until then.\n\nOpen the download page now?"]
        if {$ans eq "yes"} {
            catch {twapi::shell_execute -path https://github.com/WowOpenBox/WowOpenBox/releases/latest}
        }
        if {!$update} {
            # started with this file next to the exe: run the exe's own (or the restored) script instead
            set own [file join [info nameofexecutable] app [file tail $script]]
            if {[file readable $script]} {
                set own $script
            }
            uplevel #0 [list source -encoding utf-8 $own]
        }
    }} $wobUpdateFrame
    return
}
package require Tk
package require twapi
package require http
package require twapi_crypto
http::register https 443 ::twapi::tls_socket
# no compressed responses: often "data error" when unzipping GitHub API (unauthenticated) responses
http::config -zip 0
package require tooltip
namespace import tooltip::tooltip
# Native Windows look until the settings pick the appearance (ApplyAppearance)
ttk::style theme use vista

# -- Appearance: native "vista" ttk theme when light, our palette on "clam" when dark.
# settings(appearance): auto (follows the Windows app mode, live with Tk 9.1+), light or dark
proc AppearanceInit {} {
    global wobDark wobClassicColors wobClassicDbNames wobFieldClasses wobIsDark
    array set wobDark {
        bg #202020 fg #e8e8e8 field #2b2b2b border #3c3c3c sel #2f60d8 dis #6a6a6a
        hover #333333 accent #4c8dff slider #6a6a6a
    }
    # Classic (non ttk) widgets options -> wobDark color, changed only while at their default
    set wobClassicColors {
        -background bg -foreground fg -activebackground hover -activeforeground fg
        -highlightbackground bg -highlightcolor accent -selectbackground sel -selectforeground fg
        -insertbackground fg -disabledforeground dis -readonlybackground field -selectcolor fg
    }
    # their option database names
    set wobClassicDbNames {
        -background background -foreground foreground -activebackground activeBackground
        -activeforeground activeForeground -highlightbackground highlightBackground -highlightcolor highlightColor
        -selectbackground selectBackground -selectforeground selectForeground -insertbackground insertBackground
        -disabledforeground disabledForeground -readonlybackground readonlyBackground -selectcolor selectColor
    }
    # field colored (instead of bg) classic widget classes
    set wobFieldClasses {Entry Listbox Canvas Text Spinbox}
    # not applied yet
    set wobIsDark ""
}
AppearanceInit

proc IsDark {} {
    global settings
    # settings not loaded yet (<<AppearanceChanged>> can come early): auto
    set mode auto
    catch {set mode $settings(appearance)}
    switch -- $mode {
        dark {return 1}
        light {return 0}
    }
    return [WindowsAppsDark]
}

# The Windows app mode (Settings > Personalization > Colors), from the registry like Tk 9.1's `winfo isdark`,
# which crashes (Tk 9.1.0) for a window not shown yet, like our main window at startup
proc WindowsAppsDark {} {
    if {[catch {
        package require registry
        registry get {HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize} AppsUseLightTheme
    } light]} {
        return 0
    }
    expr {$light == 0}
}

proc DarkClassicColor {class opt} {
    global wobDark wobClassicColors wobFieldClasses
    set key [dict get $wobClassicColors $opt]
    if {$opt eq "-background" && $class in $wobFieldClasses} {
        set key field
    }
    return $wobDark($key)
}

# Classic widgets of the tree under w: dark colors for options at their default, back to the default when light
proc ClassicWidgetsColors {w dark} {
    global wobClassicColors
    set class [winfo class $w]
    # ttk widget classes are T<Name> (styled by the theme), the menu bar is drawn by Windows
    set ttk [expr {[string match T* $class] && $class ni {Toplevel Text}}]
    if {$w ne ".mbar" && !$ttk} {
        foreach opt [dict keys $wobClassicColors] {
            if {[catch {$w configure $opt} spec] || [llength $spec] != 5} {
                continue
            }
            lassign $spec - - - default current
            set darkColor [DarkClassicColor $class $opt]
            if {$dark && $current eq $default} {
                $w configure $opt $darkColor
            } elseif {!$dark && $current eq $darkColor} {
                $w configure $opt $default
            }
        }
    }
    foreach c [winfo children $w] {
        ClassicWidgetsColors $c $dark
    }
}

proc ClamDarkTheme {} {
    global wobDark
    array set c [array get wobDark]
    ttk::style theme use clam
    ttk::style configure . -background $c(bg) -foreground $c(fg) -fieldbackground $c(field) \
        -bordercolor $c(border) -lightcolor $c(bg) -darkcolor $c(bg) -troughcolor $c(field) \
        -selectbackground $c(sel) -selectforeground white -insertcolor $c(fg) -focuscolor $c(accent) \
        -arrowcolor $c(fg)
    ttk::style map . -foreground [list disabled $c(dis)] -background [list active $c(hover) disabled $c(bg)]
    ttk::style configure TButton -background $c(field) -lightcolor $c(field) -darkcolor $c(field) -padding {6 2}
    ttk::style map TButton -background [list pressed $c(sel) active $c(hover)] \
        -lightcolor [list pressed $c(sel) active $c(hover)] -darkcolor [list pressed $c(sel) active $c(hover)]
    ttk::style configure TMenubutton -background $c(field) -lightcolor $c(field) -darkcolor $c(field)
    ttk::style map TMenubutton -background [list active $c(hover)]
    foreach s {TCheckbutton TRadiobutton} {
        ttk::style configure $s -indicatorbackground $c(field) -indicatorforeground white -upperbordercolor $c(border) \
            -lowerbordercolor $c(border)
        ttk::style map $s -indicatorbackground [list selected $c(sel) active $c(hover)]
    }
    ttk::style configure TEntry -lightcolor $c(field) -darkcolor $c(field)
    ttk::style map TEntry -bordercolor [list focus $c(accent)]
    ttk::style configure TScale -background $c(slider) -lightcolor $c(slider) -darkcolor $c(slider) \
        -troughcolor $c(field) -bordercolor $c(border) -gripsize 0 -gripcount 0
    ttk::style map TScale -background [list active $c(accent)] -lightcolor [list active $c(accent)] \
        -darkcolor [list active $c(accent)]
    ttk::style configure TScrollbar -background $c(slider) -lightcolor $c(slider) -darkcolor $c(slider) \
        -troughcolor $c(bg) -bordercolor $c(bg) -arrowcolor $c(fg) -gripsize 0 -gripcount 0
    ttk::style configure TLabelframe -bordercolor $c(border)
    # flat menu bar (MenuBarAppearance)
    ttk::style layout WobMenuBar.TMenubutton {
        Menubutton.border -sticky nswe -children {Menubutton.padding -sticky nswe -children {Menubutton.label}}
    }
    ttk::style configure WobMenuBar.TMenubutton -background $c(bg) -lightcolor $c(bg) -darkcolor $c(bg) \
        -bordercolor $c(bg) -relief flat -padding {8 3} -width 0
    ttk::style map WobMenuBar.TMenubutton -background [list pressed $c(sel) active $c(hover)] \
        -lightcolor [list pressed $c(sel) active $c(hover)] -darkcolor [list pressed $c(sel) active $c(hover)] \
        -bordercolor [list pressed $c(sel) active $c(hover)]
    ttk::style configure WobMenuBar.TFrame -background $c(bg)
}

# Windows draws the native menu bar light only: when dark, our own bar (row 0 of the main window) with the same menus
proc MenuBarAppearance {} {
    global wobIsDark
    if {![winfo exists .mbar]} {
        return
    }
    set bar .darkMenuBar
    catch {destroy $bar}
    foreach b [bind .] {
        if {[string match "<Alt-Key-*>" $b] && [string match "*$bar*" [bind . $b]]} {
            bind . $b {}
        }
    }
    if {$wobIsDark ne "1"} {
        . configure -menu .mbar
        DarkMenuResetBackgrounds
        return
    }
    . configure -menu {}
    ttk::frame $bar -style WobMenuBar.TFrame
    for {set i 0} {$i <= [.mbar index end]} {incr i} {
        if {[.mbar type $i] ne "cascade"} {
            continue
        }
        set label [.mbar entrycget $i -label]
        set mb $bar.m$i
        pack [ttk::menubutton $mb -text $label -menu [.mbar entrycget $i -menu] -style WobMenuBar.TMenubutton] \
            -side left
        if {[info procs ::ttk::menubutton::Popdown] ne ""} {
            bind $mb <Button-1> {DarkMenuPost %W; break}
            bind $mb <<Invoke>> {DarkMenuPost %W; break}
        }
        # Alt+first letter opens it, like the native bar
        bind . <Alt-Key-[string tolower [string index $label 0]]> [list event generate $mb <<Invoke>>]
    }
    grid $bar -row 0 -column 0 -columnspan 2 -sticky ew
}

# The dark bar's menus are popups (Windows menu loop, during which our timers still run). Like the native bar:
# moving to another bar entry opens its menu instead, and the popup's frame (its background brush) is dark too.
proc DarkMenuInit {} {
    global env darkMenuSupport
    if {[info exists darkMenuSupport]} {
        return $darkMenuSupport
    }
    set darkMenuSupport 0
    if {[catch {
        package require cffi
        package require twapi
        cffi::Wrapper create ::wobMenuUser32 [file join $env(windir) system32 user32.dll]
        cffi::Wrapper create ::wobMenuGdi32 [file join $env(windir) system32 gdi32.dll]
        cffi::Struct create ::WobMENUINFO {
            cbSize ulong fMask ulong dwStyle ulong cyMax uint hbrBack ulonglong dwContextHelpID ulong
            dwMenuData ulonglong
        }
        cffi::Struct create ::WobMENUBARINFO {
            cbSize ulong left long top long right long bottom long hMenu ulonglong hwndMenu ulonglong flags ulong
        }
        # handles as 64 bit ints (win64 binary)
        ::wobMenuUser32 stdcall {GetMenuBarInfo WobGetMenuBarInfo} int \
            {hwnd ulonglong idObject long idItem long mbi {struct.WobMENUBARINFO inout}}
        ::wobMenuUser32 stdcall {SetMenuInfo WobSetMenuInfo} int {hmenu ulonglong mi {struct.WobMENUINFO byref}}
        ::wobMenuUser32 stdcall {RedrawWindow WobRedrawWindow} int {hwnd ulonglong rect ulonglong rgn ulonglong flags uint}
        ::wobMenuUser32 stdcall {GetMenuInfo WobGetMenuInfo} int {hmenu ulonglong mi {struct.WobMENUINFO inout}}
        ::wobMenuUser32 stdcall {EndMenu WobEndMenu} int {}
        ::wobMenuGdi32 stdcall {CreateSolidBrush WobCreateSolidBrush} ulonglong {color ulong}
    } err]} {
        Debug "No dark menu support: $err"
        return 0
    }
    set darkMenuSupport 1
}

proc DarkMenuPost {mb} {
    global darkMenuNext darkMenuWatch
    if {[$mb instate disabled] || [set menu [$mb cget -menu]] eq ""} {
        return
    }
    set darkMenuNext ""
    $mb state pressed
    if {[DarkMenuInit]} {
        set darkMenuWatch [after 1 [list DarkMenuWatch $mb $menu 1]]
    }
    # returns once the menu is closed
    ttk::menubutton::Popdown $mb
    catch {after cancel $darkMenuWatch}
    if {[winfo exists $mb]} {
        $mb state !pressed
    }
    if {$darkMenuNext ne "" && [winfo exists $darkMenuNext]} {
        after idle [list DarkMenuPost $darkMenuNext]
    }
}

# Context menus: tk_popup with the dark frame too
proc WobPopup {menu x y} {
    global wobIsDark
    set id ""
    if {$wobIsDark eq "1" && [DarkMenuInit]} {
        set id [after 1 [list catch [list DarkMenuBackground $menu]]]
    }
    # returns once the menu is closed
    tk_popup $menu $x $y
    after cancel $id
}

proc DarkMenuWatch {mb menu first} {
    global darkMenuNext darkMenuWatch
    if {![winfo exists $mb]} {
        return
    }
    if {$first} {
        catch {DarkMenuBackground $menu}
    }
    set w [winfo containing {*}[winfo pointerxy $mb]]
    if {$w ne "" && $w ne $mb && [winfo parent $w] eq [winfo parent $mb] && [winfo class $w] eq "TMenubutton"} {
        set darkMenuNext $w
        WobEndMenu
        return
    }
    set darkMenuWatch [after 50 [list DarkMenuWatch $mb $menu 0]]
}

# Background brush of the open popup menu (Tk only draws the entries)
proc DarkMenuBackground {menu} {
    global darkMenuBrush darkMenuBrushed
    lassign [winfo rgb $menu [$menu cget -background]] r g b
    set color [expr {(($b >> 8) << 16) | (($g >> 8) << 8) | ($r >> 8)}]
    foreach popup [twapi::find_windows -class "#32768" -pids [list [pid]]] {
        set hwnd [lindex $popup 0]
        # its menu (OBJID_CLIENT of a popup menu window)
        set mbi [dict create cbSize [::WobMENUBARINFO size] left 0 top 0 right 0 bottom 0 hMenu 0 hwndMenu 0 flags 0]
        set hmenu 0
        if {[WobGetMenuBarInfo $hwnd -4 0 mbi]} {
            set hmenu [dict get $mbi hMenu]
        }
        if {!$hmenu} {
            continue
        }
        if {![info exists darkMenuBrush($color)]} {
            set darkMenuBrush($color) [WobCreateSolidBrush $color]
        }
        # for the reset to light: by menu path, so recreated menus don't add up
        set darkMenuBrushed($menu) $hmenu
        set mi [dict create cbSize [::WobMENUINFO size] fMask 2 dwStyle 0 cyMax 0 hbrBack 0 dwContextHelpID 0 \
            dwMenuData 0]
        if {[WobGetMenuInfo $hmenu mi] && [dict get $mi hbrBack] == $darkMenuBrush($color)} {
            continue
        }
        DarkMenuSetBrush $hmenu $darkMenuBrush($color)
        # RDW_INVALIDATE RDW_ERASE RDW_FRAME RDW_ALLCHILDREN RDW_UPDATENOW
        WobRedrawWindow $hwnd 0 0 0x585
    }
}

proc DarkMenuSetBrush {hmenu brush} {
    # MIM_BACKGROUND | MIM_APPLYTOSUBMENUS
    WobSetMenuInfo $hmenu [dict create cbSize [::WobMENUINFO size] fMask 0x80000002 dwStyle 0 cyMax 0 \
        hbrBack $brush dwContextHelpID 0 dwMenuData 0]
}

# Back to the default background (light)
proc DarkMenuResetBackgrounds {} {
    global darkMenuBrushed
    foreach {menu hmenu} [array get darkMenuBrushed] {
        if {[winfo exists $menu]} {
            catch {DarkMenuSetBrush $hmenu 0}
        }
    }
    array unset darkMenuBrushed
}

# Our own ttk styles: they belong to a theme, so again after each theme change
proc WobStyles {} {
    global settings
    if {[llength [info commands OverlayFontSizes]] && [info exists settings(overlayFontSize1)]} {
        OverlayFontSizes
    }
    ttk::style configure WobHotkeyFailed.TButton -foreground red
    ttk::style configure WobHotkeyWarn.TButton -foreground #E07000
    if {"WOBBold" in [font names]} {
        ttk::style configure WobHotkeyCapture.TButton -font WOBBold
        ttk::style configure WobBoldButton.TButton -font WOBBold
    }
}

proc TitleBarAppearance {w {again 0}} {
    global settings
    # (not on hidden windows: no effect there)
    if {![winfo exists $w] || [winfo toplevel $w] ne $w || [wm overrideredirect $w] || ![winfo ismapped $w]} {
        return
    }
    # Tk 9.1+, auto follows Windows
    catch {wm attributes $w -appearance $settings(appearance)}
    if {$again} {
        # just mapped: sometimes too early for the title bar to show it, set it again a bit later
        after 100 [list TitleBarAppearance $w]
    }
}

proc AllToplevels {{w .}} {
    set res {}
    if {[winfo toplevel $w] eq $w} {
        lappend res $w
    }
    foreach c [winfo children $w] {
        lappend res {*}[AllToplevels $c]
    }
    return $res
}

proc ApplyAppearance {args} {
    global wobIsDark wobDark wobClassicColors wobClassicDbNames wobFieldClasses
    set dark [IsDark]
    foreach w [AllToplevels] {
        TitleBarAppearance $w
    }
    if {$dark eq $wobIsDark} {
        return
    }
    Debug "Appearance: dark $dark"
    set wobIsDark $dark
    if {$dark} {
        ClamDarkTheme
        # classic widgets created from now on
        foreach {opt key} $wobClassicColors {
            option add *[dict get $wobClassicDbNames $opt] $wobDark($key) widgetDefault
        }
        foreach class $wobFieldClasses {
            option add *$class.background $wobDark(field) widgetDefault
        }
    } else {
        ttk::style theme use vista
        option clear
    }
    WobStyles
    ClassicWidgetsColors . $dark
    MenuBarAppearance
    LayoutRecolor
}

# Once the settings are loaded: new windows get the forced light/dark title bar too, follow Windows changes
proc AppearanceBindings {} {
    # once, the script can be sourced again on update
    if {[string first TitleBarAppearance [bind all <Map>]] < 0} {
        bind all <Map> {+TitleBarAppearance %W 1}
    }
    bind . <<AppearanceChanged>> ApplyAppearance
}


# start not showing top level for error dialogs
wm state . withdrawn
# Update in progress detected
array set updateCheck {}
catch {array set updateCheck [info frame -1]}
if {[info exists updateCheck(proc)] && $updateCheck(proc)=="::CheckForUpdates"} {
    puts stderr "Update detected!"
    set isUpdate 1
    # keep oldVersion as the binary/bootstrap's version even in update
    if {![info exists oldVersion]} {
        set oldVersion $vers
    }
    set previousVersion $vers
    # cancel all background tasks
    after cancel [after info]
} else {
    set isUpdate 0
    if {[info exists vers] && ![info exists oldVersion]} {
        set oldVersion $vers
    }
}


set vers "dev"

proc Debug {msg} {
    global settings forceDebug
    if {$forceDebug || $settings(DEBUG)} {
        puts "DEBUG $msg"
    }
}


proc EnableDisableWindows {enable} {
    if {$enable} {
        catch {tk busy forget .layout}
        catch {tk busy forget .overlayConfig}
        catch {tk busy forget .}
    } else {
        catch {tk busy hold .}
        catch {tk busy hold .overlayConfig}
        catch {tk busy hold .layout}
        update
    }
}


# Windows' message box is always light: when dark, Tk's own (ttk, so our dark theme)
proc MessageBox {args} {
    global wobIsDark
    if {[info exists wobIsDark] && $wobIsDark eq "1" && ([info procs ::tk::MessageBox] ne ""
            || [auto_load ::tk::MessageBox])} {
        return [::tk::MessageBox {*}$args]
    }
    tk_messageBox {*}$args
}

proc WobMessage {args} {
    global hotkeyOk
    set hotkeyOk 0
    Debug "WOB message $args"
    EnableDisableWindows 0
    set ret [MessageBox {*}$args]
    EnableDisableWindows 1
    set hotkeyOk 1
    return $ret
}

proc WobError {title msg} {
    puts stderr "Error $title: $msg"
    WobMessage -type ok -icon error -title $title -message $msg
}

set SETTINGS_PREFIX "wowopenboxSettings"
set SETTINGS_SUFFIX ".tcl"
set SETTINGS_BASE "$SETTINGS_PREFIX$SETTINGS_SUFFIX"

proc HasArg {argName} {
    global argv
    expr {[lsearch $argv $argName]!=-1}
}

# Microsoft Store (MSIX) install, marked by a WowOpenBox.store file next to the exe: that folder is read-only and
# the Store does the updates, so settings and profiles go in Documents\WowOpenBox. Returns "" when not in the Store.
proc StoreDataDir {exeDir} {
    if {![file exists [file join $exeDir "WowOpenBox.store"]]} {
        return ""
    }
    if {[catch {twapi::get_shell_folder csidl_personal} docs] || $docs eq ""} {
        set docs [file join $::env(USERPROFILE) Documents]
    }
    return [file join [file normalize $docs] WowOpenBox]
}

# Store install: copies the package's Files\ (launchwow .bat files, LaunchWoW.txt) to the settings dir, as the
# install folder is hidden. The .bat files only when missing (keeps the user's edits), the .txt ones when changed.
# A refused copy (Controlled folder access) is reported, and retried at the next start.
proc StoreCopyFiles {exeDir storeDir} {
    set failed ""
    foreach f [glob -nocomplain -directory [file join $exeDir Files] *] {
        set dest [file join $storeDir [file tail $f]]
        if {[file exists $dest] && ([string match -nocase *.bat $f] || [StoreSameFile $f $dest])} {
            continue
        }
        if {[catch {file copy -force $f $dest} err]} {
            Debug "Store: can't copy $f to $dest: $err"
            if {$failed eq ""} {
                set failed [list $storeDir $err]
            }
        } else {
            Debug "Store: copied $f to $dest"
        }
    }
    if {$failed ne ""} {
        ProtectedFolderError "Error copying files" "Unable to copy the launchwow .bat files and LaunchWoW.txt to" \
            {*}$failed "Until then they're not in that folder (they're copied there when WOB2027 starts)"
    }
}

proc StoreSameFile {a b} {
    if {[file size $a] != [file size $b]} {
        return 0
    }
    set content {}
    foreach f [list $a $b] {
        set fd [open $f rb]
        lappend content [read $fd]
        close $fd
    }
    expr {[lindex $content 0] eq [lindex $content 1]}
}

if {![info exists wobInitDone]} {
    set wobInitDone 1
    set forceDebug 0
    array set settings {DEBUG 0}
    if {[HasArg "-debug"]} {
        set forceDebug 1
        catch {console show}
        Debug "WOB $vers called with -debug"
    }
    if {[HasArg "-profile"]} {
        set initProfile [lindex $argv end]
        Debug "WOB requested profile '$initProfile'"
    }
    # TOS compliance - do it first so the binary can't possibly be used for broadcasting
    if {[catch {
        rename twapi::SendInput {}
        rename twapi::Twapi_SendUnicode {}
        rename twapi::SetCursorPos {}
        rename twapi::BlockInput {}
    } err]} {
        Debug "Error in removing primitive: $err"
    }
    # Settings and updated code directory
    # -- App utils - save settings
    set script_path [file normalize [info script]]
    set app_dir [file dirname $script_path]
    set img_dir [file dirname $script_path]
    set script_name [file tail $script_path]
    Debug "Original app_dir: $app_dir (script [info script])"
    # Normalize appdir in case we're inside the binary
    set inExe [regsub -nocase {/[^/]+\.exe/app$} $app_dir {} app_dir]
    # Tcl 9 exe: its zip is mounted at //zipfs:/app (and we're in its app/)
    if {!$inExe && [string match -nocase "//zipfs:/app/*" $app_dir]} {
        set app_dir [file dirname [file normalize [info nameofexecutable]]]
        set inExe 1
    }
    Debug "Post exe detection app_dir: $app_dir"
    set inStore 0
    if {$inExe} {
        set storeDir [StoreDataDir $app_dir]
        if {$storeDir ne ""} {
            # refused by Controlled folder access: reported when saving
            if {[catch {file mkdir $storeDir} err]} {
                Debug "Store: can't create $storeDir: $err"
            }
            set storeExeDir $app_dir
            set app_dir $storeDir
            set inStore 1
            Debug "Microsoft Store install, settings in $app_dir"
        }
    }
    set SETTINGS_FILE [file join $app_dir $SETTINGS_BASE]
    set update_path [file join $app_dir $script_name]
    Debug "Base settings: $SETTINGS_FILE"
    if {$inExe && !$inStore} {
        # We're inside the exe, check for updated code
        Debug "In EXE, checking for code outside: $update_path"
        if {[file readable $update_path]} {
            if {[catch {source -encoding utf-8 $update_path} err]} {
                WobError "WOB/OMB error: update file error" \
                 "Please delete [file nativename $update_path] and restart\n\n$err\n$errorInfo"
                exit 1
            } else {
                Debug "Control passed to local file $update_path"
                return
            }
        }
    }
}

# {updateUrl name description} of the latest release JSON (GitHub sometimes sends it indented), updateUrl "" if
# it has no .tkapp
proc ReleaseInfo {body} {
    set updateUrl ""
    set name ""
    set description ""
    regexp {"browser_download_url":\s*"(https://github\.com/WowOpenBox/WowOpenBox/releases/download/[^"]+\.tkapp)"} \
        $body all updateUrl
    # (JSON strings: no .*? here, Tcl makes the whole regexp greedy after \s*)
    regexp {"name":\s*"((?:[^"\\]|\\.)*)"} $body all name
    regexp {"body":\s*"((?:[^"\\]|\\.)*)"} $body all description
    regsub -all {\\r} $description "" description
    regsub -all {\\n} $description "\n" description
    list $updateUrl $name [string trimright $description]
}

proc CheckForUpdates {silent} {
    global vers update_path settings errorInfo inStore
    if {[info exists inStore] && $inStore} {
        # no network access from the Store build: the Store checks, when the user wants
        if {!$silent} {
            set ans [WobMessage -type yesno -icon info -title "Updates" \
                -message "This WowOpenBox ($vers) is from the Microsoft Store, which installs its updates.\n\nOpen its Store page to check for an update now?"]
            if {$ans eq "yes"} {
                StorePage
            }
        }
        return
    }
    set url "https://api.github.com/repos/WowOpenBox/WowOpenBox/releases/latest"
    if {[catch {set token [http::geturl $url]} err]} {
        WobError "WOB2027 network error" "Url fetch error $err"
        return
    }
    set settings(lastUpdateChecked) [clock seconds]
    SaveSettings
    set body [http::data $token]
    if {[string match "*/tag/$vers\",*" $body]} {
        if {$silent} {
            Debug "Already running latest $vers"
            return
        }
        WobMessage -type ok -icon info -title "Already uptodate" \
            -message "You're already running the latest version $vers"
        return
    }
    lassign [ReleaseInfo $body] updateUrl name description
    if {$updateUrl eq ""} {
        Debug "--- Update not found in $url ---\n$body\n--- end of $url ---"
        WobError "Update Error" "Couldn't find update in latest release - please report as a bug"
        return
    }
    Debug "Found update $updateUrl : $name ($description)"
    if {![regexp {/(v[^/]+)/} $updateUrl all newVersion]} {
        WobError "Update Error" "Couldn't find version in update url: $updateUrl\nPlease report this bug!"
        return
    }
    set doUpdate [WobMessage -type yesno -icon question -title "Update Available" \
            -message "$newVersion is available:\n\n$name\n\n$description\n\nDo you want to install it?"]
    Debug "Do update is $doUpdate"
    if {$doUpdate=="no"} {
        return
    }
    if {[catch {set token [http::geturl $updateUrl]} err]} {
        WobError "Update error" "Update fetch error for\n$updateUrl\n$err"
        return
    }
    set ncode [http::ncode $token]
    if {$ncode == 301 || $ncode == 302} {
        upvar #0 $token state
        array set meta $state(meta)
        set location "not-found!"
        if {[info exists meta(Location)]} {
            set location $meta(Location)
        }
        if {[info exists meta(location)]} {
            set location $meta(location)
        }
        Debug "Got a redirect $ncode: $location"
        if {[catch {set token [http::geturl $location]} err]} {
            WobError "Update error" "Update fetch error for redirected\n$location\n$err"
            return
        }
        set ncode [http::ncode $token]
    }
    if {$ncode != 200} {
        WobError "Update error" "Update error code $ncode for\n$updateUrl"
        return
    }
    set body [http::data $token]
    set backup_path ${update_path}.$vers.bak
    # delete older backups
    catch {file delete {*}[glob ${update_path}.*.bak]}
    # can error when in exe...
    catch {file rename -force $update_path $backup_path}
    set f [open $update_path w+]
    fconfigure $f -translation binary
    puts -nonewline $f $body
    close $f
    Debug "Updated $update_path"
    WobMessage -type ok -icon info -title "Download complete" \
            -message "Backed up previous version as $backup_path - ready to restart with $newVersion"
    if {[catch {uplevel #0 [list source -encoding utf-8 $update_path]} err]} {
       WobError "Update error" "Error in new downloaded script:\n$err\n$errorInfo\n\nPlease screenshot this and report this bug!"
       return
    }
    Debug "Control passed successfully to updated file $newVersion"
}


# -- UI

proc NewProfile {} {
    global settings profileName
    set t .newProfile
    set profileName {}
    EnableDisableWindows 0
    toplevel $t
    wm resizable $t 0 0
    wm title $t "WOB/OMB New Profile Name..."
    ttk::label  $t.l -text "Save settings as new Profile named:"
    ttk::entry  $t.e -textvar profileName
    bind $t.e <Return> {set doneDialog 1}
    ttk::button $t.ok -text OK -command {set doneDialog 1}
    ttk::button $t.cancel -text Cancel -command "set profileName {}; set doneDialog 1"
    bind $t.e <Escape> "$t.cancel invoke"
    # closing the window cancels (else waits forever with the main window busy)
    wm protocol $t WM_DELETE_WINDOW "$t.cancel invoke"
    grid $t.l - -sticky news -padx 4 -pady 4
    grid $t.e - -sticky news -padx 4 -pady 4
    grid $t.ok $t.cancel -padx 4 -pady 4
    focus $t.e
    UpdateHandles
    vwait doneDialog
    destroy $t
    EnableDisableWindows 1
    if {$profileName!=""} {
        Debug "New profile dialog returned $profileName"
        set settings(profile) $profileName
        SaveSettings
    } else {
        Debug "New profile cancelled"
    }
}

proc ProfileFileName {profile} {
    global app_dir SETTINGS_PREFIX SETTINGS_SUFFIX
    set p $profile
    if {$p=="Default"} {
        set p ""
    }
    set path [file join $app_dir "$SETTINGS_PREFIX$p$SETTINGS_SUFFIX"]
    Debug "For profile $profile path: $path"
    return $path
}

proc RefreshProfiles {} {
    global app_dir SETTINGS_PREFIX SETTINGS_SUFFIX settings
    set settings(profiles) [list "Default"]
    foreach fn [glob [file join $app_dir "${SETTINGS_PREFIX}*${SETTINGS_SUFFIX}"]] {
        # suffix starts with a . so \ it
        set p ""
        regexp "^.*${SETTINGS_PREFIX}(.*)\\${SETTINGS_SUFFIX}$" $fn all p
        Debug "Found file $fn -> $p"
        if {$p==""} {
            continue
        }
        lappend settings(profiles) $p
    }
    if {[lsearch -exact $settings(profiles) $settings(profile)] == -1} {
        WobError "Profile error" "Profile $settings(profile) not found; resetting to Default"
        set settings(profile) "Default"
    }
    UpdateProfilesMenu
    LoadProfile
}

proc SaveSettings {args} {
    global SETTINGS_FILE settings app_dir isPaused prevOL loadedProfile
    if {$isPaused && $prevOL} {
        set settings(showOverlay) 1
    }
    set p $settings(profile)
    # (a new profile: the settings in memory are now its own)
    set loadedProfile $p
    if {$p!="Default"} {
        Debug "SaveSettings for profile $p"
        if {[lsearch $settings(profiles) $p]==-1} {
            Debug "New profile $p"
            lappend settings(profiles) $p
            UpdateProfilesMenu
        }
        set pMode 1
        set pf [ProfileFileName $p]
        set own {}
        foreach i [array names settings] {
            if {$i ni [SharedSettings]} {
                lappend own $i $settings($i)
            }
        }
        if {![WriteSettingsFile $pf [SettingsContent $own]]} {
            return
        }
    }
    Debug "SaveSettings base $SETTINGS_FILE (from cb $args)"
    # the base file is also the Default profile: from another profile, only its shared settings change
    array set base [array get settings]
    if {$p!="Default"} {
        array set base [DefaultProfileSettings]
        foreach i [SharedSettings] {
            if {[info exists settings($i)]} {
                set base($i) $settings($i)
            }
        }
    }
    WriteSettingsFile $SETTINGS_FILE [SettingsContent [array get base]]
}

# Settings file content for the settings in the name value list kv
proc SettingsContent {kv} {
    set content "array set settings \{\n"
    foreach {i v} [lsort -stride 2 -index 0 $kv] {
        append content "\t$i\t[list $v]\n"
    }
    append content "\}\n"
}

# Settings for all the profiles, only in the base settings file (not in the profile files)
proc SharedSettings {} {
    return {profile profiles games lastUpdateChecked profilesNotRotated}
}

# The Default profile's settings, from the base settings file
proc DefaultProfileSettings {} {
    global SETTINGS_FILE
    SettingsFileValues $SETTINGS_FILE
}

# The settings of a settings file ("array set settings {...}", maybe edited by the user) run in a safe
# interpreter, as LoadSettings sources it. "" if not readable.
proc SettingsFileValues {path} {
    set i [interp create -safe]
    if {[catch {
        set f [open $path]
        fconfigure $f -encoding utf-8
        set content [read $f]
        close $f
        $i eval $content
        set s [$i eval {array get settings}]
    } err]} {
        catch {close $f}
        interp delete $i
        Debug "Settings not readable from $path: $err"
        return ""
    }
    interp delete $i
    return $s
}

# Writes a settings file: in a temporary file renamed over it, so a refused write doesn't leave it empty.
# Returns 1 if saved; else reports the error (once per session, settings are saved often) and returns 0.
proc WriteSettingsFile {path content} {
    global settingsSaveErrorShown inStore
    set tmp $path.tmp
    if {![catch {
        set f [open $tmp w]
        fconfigure $f -encoding utf-8
        puts -nonewline $f $content
        close $f
        file rename -force $tmp $path
    } err]} {
        return 1
    }
    catch {close $f}
    if {[file isfile $tmp]} {
        catch {file delete $tmp}
    }
    Debug "Saving settings to $path failed: $err"
    ProtectedFolderError "Error saving settings" "Unable to save the settings to" $path $err \
        "Until then your changes aren't saved"
    return 0
}

# A write refused in the settings folder, most likely by Controlled folder access: reported once per session (the
# settings are saved often, and the cause is the same for all the files).
proc ProtectedFolderError {title what path err consequence} {
    global settingsSaveErrorShown inStore
    if {[info exists settingsSaveErrorShown]} {
        return
    }
    set settingsSaveErrorShown 1
    set where "Please do not put WOB20*.exe in a system/special/protected folder, put it on your Desktop instead for instance.\n\n"
    if {[info exists inStore] && $inStore} {
        set where ""
    }
    WobError $title \
        "$what\n[file nativename $path]\n($err)\n\n${where}Most likely Windows Security's \"Controlled folder access\" blocked it: it stops apps it doesn't know from changing files in Documents, Desktop... (Windows shows \"Unauthorized changes blocked\"). To allow WOB2027: Windows Security > Virus & threat protection > Protection history, open the \"Protected folder access blocked\" entry, Actions > Allow on device.\n\n$consequence (this message is shown once)."
}

# Our windows' positions are per profile (e.g. in a hole of its layout): while windows move they're only
# updated in memory (settings(*Geometry)), so the ones of the profile being left are written to its file
# (just those: its other changes not saved stay so)
proc SaveProfileGeometry {profile} {
    global settings
    set pf [ProfileFileName $profile]
    array set s [SettingsFileValues $pf]
    if {![array size s]} {
        return
    }
    set changed 0
    foreach k [array names settings *Geometry] {
        if {![info exists s($k)] || $s($k) ne $settings($k)} {
            set s($k) $settings($k)
            set changed 1
        }
    }
    if {$changed} {
        Debug "Saving window positions of profile $profile"
        WriteSettingsFile $pf [SettingsContent [array get s]]
    }
}

# Toplevels whose position RememberGeometry keeps: tw -> {key withSize}
array set rememberedGeometry {}

# After a profile switch: our open windows go where they were in that profile
proc ApplyProfileGeometry {} {
    global settings rememberedGeometry
    foreach tw [lsort [array names rememberedGeometry]] {
        lassign $rememberedGeometry($tw) key withSize
        if {[winfo exists $tw] && [info exists settings($key)]} {
            PlaceOnScreen $tw $settings($key) $withSize
        }
    }
}

# Moves toplevel tw to geometry g (its position only unless withSize), then if less than half of it is on
# the monitors (e.g. a profile from before a monitor change), into the closest monitor's work area
proc PlaceOnScreen {tw g withSize} {
    if {!$withSize} {
        regexp {[+-]-?\d+[+-]-?\d+$} $g g
    }
    if {[catch {wm geometry $tw $g}] || ![winfo ismapped $tw]} {
        return
    }
    update idletasks
    if {[catch {twapi::get_window_coordinates [list [wm frame $tw] HWND]} rect]
            || ![regexp {\+(-?\d+)\+(-?\d+)$} [wm geometry $tw] -> x y]} {
        return
    }
    lassign [OnScreenShift $rect [MonitorsInfo]] dx dy
    if {$dx || $dy} {
        Debug "Moving $tw by $dx,$dy to be on screen"
        wm geometry $tw +[expr {$x+$dx}]+[expr {$y+$dy}]
    }
}

# {dx dy} moving the window rectangle {left top right bottom} into the work area of the monitor it's most on
# (else the closest to its center) when less than half of it is on the monitors, else {0 0}
proc OnScreenShift {rect monitors} {
    lassign $rect l t r b
    set cx [expr {($l+$r)/2}]
    set cy [expr {($t+$b)/2}]
    set visible 0
    set best ""
    foreach m $monitors {
        lassign [dict get $m -extent] x1 y1 x2 y2
        set overlap [expr {max(0, min($r, $x2)-max($l, $x1)) * max(0, min($b, $y2)-max($t, $y1))}]
        incr visible $overlap
        set dist [expr {hypot(max($x1-$cx, 0, $cx-$x2), max($y1-$cy, 0, $cy-$y2))}]
        if {$best eq "" || $overlap > $bestOverlap || ($overlap == $bestOverlap && $dist < $bestDist)} {
            set best $m
            set bestOverlap $overlap
            set bestDist $dist
        }
    }
    if {$best eq "" || 2*$visible >= ($r-$l)*($b-$t)} {
        return {0 0}
    }
    lassign [dict get $best -workarea] x1 y1 x2 y2
    list [OnScreenShift1 $l $r $x1 $x2] [OnScreenShift1 $t $b $y1 $y2]
}

# Shift putting the from-to segment within min-max (its start at min when too long)
proc OnScreenShift1 {from to min max} {
    set d 0
    if {$to > $max} {
        set d [expr {$max-$to}]
    }
    if {$from+$d < $min} {
        set d [expr {$min-$from}]
    }
    return $d
}

proc LoadProfile {} {
    global settings layoutMirrored layoutFixedSpots loadedProfile
    set profile $settings(profile)
    set pf [ProfileFileName $profile]
    set started [winfo exists .logo]
    set previous ""
    if {[info exists loadedProfile]} {
        set previous $loadedProfile
        if {$started} {
            SaveProfileGeometry $previous
        }
    }
    # profiles saved before mirrors / fixed spots existed don't have them: none rather than the previous profile's
    set prev [list mirrors $settings(mirrors) layoutMirrored $settings(layoutMirrored) \
        layoutFixedSpots $settings(layoutFixedSpots)]
    array set settings {mirrors {} layoutMirrored 0 layoutFixedSpots 0}
    if {[catch {source -encoding utf-8 $pf} err]} {
        array set settings $prev
        puts stderr "Error sourcing profile $pf\n$err"
        WobError "WOB2027 profile error" \
            "Your $pf has an error: $err\nYou can remove it and use Refresh Profiles in the menu."
        set settings(profile) "Default"
        return
    }
    # Otherwise can be reset when switching from Profile N back to Default
    set settings(profile) $profile
    set loadedProfile $profile
    if {$started && $previous ne $profile} {
        ApplyProfileGeometry
    }
    # the Window Layout checkboxes, applied by its Save and Apply
    set layoutMirrored $settings(layoutMirrored)
    set layoutFixedSpots $settings(layoutFixedSpots)
    AfterSettings
    # before ResetAll: the previous profile's mirrors don't match the new settings(mirrors)
    # at startup that's done once the main window is shown (creating the mirrors would create it
    # hidden at the Windows default position, where it would go back when shown)
    if {[winfo exists .logo]} {
        MirrorsRebuild
    }
    ResetAll
}

# Profiles cycled through by the next/previous profile hotkeys
proc RotatedProfiles {} {
    global settings
    set l {}
    foreach p $settings(profiles) {
        if {[lsearch -exact $settings(profilesNotRotated) $p] == -1} {
            lappend l $p
        }
    }
    return $l
}

proc SwitchProfile {dir} {
    global settings
    set rot [RotatedProfiles]
    set n [llength $rot]
    if {$n == 0} {
        Debug "SwitchProfile: no profile in rotation"
        return
    }
    set i [lsearch -exact $rot $settings(profile)]
    if {$i == -1} {
        # current profile isn't in the rotation: go to its first (next) or last (previous) one
        set i [expr {$dir > 0 ? -1 : 0}]
    }
    set p [lindex $rot [expr {($i+$dir+$n)%$n}]]
    if {$p eq $settings(profile)} {
        Debug "SwitchProfile: $p is the only profile in rotation"
        return
    }
    Debug "Switching profile $settings(profile) -> $p"
    set settings(profile) $p
    LoadProfile
}

# Deferred as LoadProfile re-registers all hotkeys, including the one being handled
proc NextProfile {} {
    Defer 0 {SwitchProfile 1}
}

proc PreviousProfile {} {
    Defer 0 {SwitchProfile -1}
}

proc UpdateProfileRotation {} {
    global settings profileRotated
    set settings(profilesNotRotated) {}
    foreach p $settings(profiles) {
        if {!$profileRotated($p)} {
            lappend settings(profilesNotRotated) $p
        }
    }
    Debug "Profiles not rotated: $settings(profilesNotRotated)"
    SaveSettings
}

# Stays up (unlike a menu) so several profiles can be checked/unchecked
proc ProfileRotationDialog {} {
    global settings profileRotated
    set tw .profileRotation
    if {![winfo exists $tw]} {
        toplevel $tw
        wm title $tw "WOB Profiles in rotation"
        wm resizable $tw 0 0
        RememberGeometry $tw profileRotationGeometry
        grid [ttk::label $tw.l -text "Profiles cycled through by\n[HK nextProfile] (next) and [HK previousProfile] (previous):"] -padx 8 -pady 4 -sticky w
        grid [ttk::button $tw.close -text Close -command [list destroy $tw]] -row 2 -padx 8 -pady 6
        UpdateHandles
    }
    # (re)create the checkbuttons, the profiles list may have changed
    catch {destroy $tw.f}
    grid [ttk::frame $tw.f] -row 1 -padx 8 -sticky w
    array unset profileRotated
    set i 0
    foreach p $settings(profiles) {
        set profileRotated($p) [expr {[lsearch -exact $settings(profilesNotRotated) $p] == -1}]
        grid [ttk::checkbutton $tw.f.cb[incr i] -text $p -variable profileRotated($p) -command UpdateProfileRotation] -sticky w
    }
    wm state $tw normal
    raise $tw
}

proc LoadSettings {} {
    global SETTINGS_FILE settings app_dir loadedProfile
    # (the base file sourced below is Default's: not the current profile's positions to save)
    unset -nocomplain loadedProfile
    if {[file exists $SETTINGS_FILE]} {
        if {[catch {source -encoding utf-8 $SETTINGS_FILE} err]} {
            puts stderr "Could not source $SETTINGS_FILE\n$err"
            WobError "WOB2027 settings error" \
                "Your $SETTINGS_FILE has an error: $err"
        } else {
            if {$settings(profile)!="Default"} {
                LoadProfile
            } else {
                set loadedProfile Default
            }
        }
    }
    AfterSettings
}

proc UnregisterHotkeys {} {
    global allHotKeys hotkeyFailed
    Debug "Unregistering previous hotkeys"
    foreach hk $allHotKeys {
        twapi::unregister_hotkey $hk
    }
    set allHotKeys {}
    array unset hotkeyFailed *
}


proc IsInside {x y x1 y1 x2 y2} {
    expr {$x>=$x1 && $x<=$x2 && $y>=$y1 && $y<=$y2}
}

# Whether the top left corner of a saved WxH+X+Y geometry is on one of the current monitors
# (the monitors may have changed since; that's enough to drag it back, and some like them barely visible)
proc GeometryOnScreen {g} {
    if {![regexp {\+(-?\d+)\+(-?\d+)$} $g -> x y]} {
        return 0
    }
    foreach monitor [MonitorsInfo] {
        lassign [dict get $monitor -extent] x1 y1 x2 y2
        if {[IsInside $x $y $x1 $y1 $x2 $y2]} {
            return 1
        }
    }
    Debug "Saved geometry $g is off screen"
    return 0
}

# Puts toplevel tw back where it was (settings(key), with its size if withSize) unless that's off screen,
# and keeps settings(key) up to date. Returns 1 if restored
proc RememberGeometry {tw key {withSize 0}} {
    global settings rememberedGeometry
    set rememberedGeometry($tw) [list $key $withSize]
    set restored 0
    if {[info exists settings($key)] && [GeometryOnScreen $settings($key)]} {
        set g $settings($key)
        if {!$withSize} {
            regexp {[+-]-?\d+[+-]-?\d+$} $g g
        }
        set restored [expr {![catch {wm geometry $tw $g}]}]
    }
    bind $tw <Configure> [list RecordGeometry $tw $key %W]
    return $restored
}

proc RecordGeometry {tw key w} {
    global settings
    # also called for the widgets inside
    if {$w eq $tw} {
        set settings($key) [wm geometry $tw]
    }
}

proc AfterSettings {} {
    global settings maxNumW slot2handle
    if {$settings(hk,swapNextWindow)=="Binding for next window swap is set on 'hk1,swap'"} {
        set settings(hk,swapNextWindow) "Ctrl-0xC0"
    }
    # Removed round robin settings
    foreach k {rrKeyList rrKeyListAll rrKeyListCustom rrKeyListDirect rrCustomExcludeList rrModExcludeList
               rrInterval rrIndicator,label hk,rrToggle autoResetDirect} {
        unset -nocomplain settings($k)
    }
    set toAdd "SndVol.exe"
    if {[lsearch -exact $settings(dontCaptureList) $toAdd]==-1} {
        lappend settings(dontCaptureList) $toAdd
    }
    if {[info exists settings(overlayBig)]} {
        if {!$settings(overlayBig)}	{
            set settings(overlayFontSize2) $settings(overlayFontSize1)
        }
        unset settings(overlayBig)
    }
    RegisterAllHotkeys
    # Set mouse control to current values
    InitMouseFollow
    global mouseRaise
    set mouseRaise [GetMouseRaise]
    LoadLayout
    Overlay
    Debug "Settings (re)Loaded."
}

proc MouseFollowToggle {} {
    global mouseFollow
    set mouseFollow [expr {1-$mouseFollow}]
    UpdateMouseFollow
}

proc RevertMouseFollow {} {
    global settings mouseFollow mouseTouched
    if {![info exists mouseTouched]} {
        # exiting before the startup read Windows' setting (e.g. another copy running): never changed it
        return
    }
    if {!$settings(mouseFocusOffAtExit) && $mouseFollow} {
        Debug "Keeping mouse focus mode on on exit"
        ApplyMouseFollow 1
        return
    }
    ApplyMouseFollow 0
}

catch {rename exit _real_exit}
wm protocol . WM_DELETE_WINDOW exit

proc exit {{status 0}} {
    Debug "Exit $status called"
    catch {destroy .clip}
    after cancel [after info]
    catch UnstackWindows
    RevertMouseFollow
    update
    after cancel [after info]
    _real_exit $status
}

proc FocusFollowMouseToggle {} {
    Debug "Follow mouse toggle requested"
    .mf configure -state normal
    .mf invoke
}

proc updateIndex {args} {
    global nextWindow maxNumW pos windowSize stayOnTop settings slot2handle sot
    Debug "nextWindow is $nextWindow - args $args"
    # its own layout area (n+1 with fixed spots)
    set a [WindowArea $nextWindow]
    # Window Layout open: its draft (not saved yet) for that window, see LayoutToMain/MainToLayout
    if {[winfo exists .layout.c] && $a ne "" && [set draft [SizeOfWindow wow$a]] ne ""} {
        lassign $draft x y w h
        set windowSize "$w $h"
        set pos "$x $y"
        if {[info exists sot($a)]} {
            set stayOnTop $sot($a)
        }
        UpdateLayoutInfo wow$a
    } elseif {$a ne "" && [info exists settings($a,size)]} {
        set windowSize $settings($a,size)
        set pos $settings($a,posXY)
        if {[info exists settings($a,stayOnTop)]} {
            set stayOnTop $settings($a,stayOnTop)
        }
    }
    .csop configure -text "Wow window $nextWindow always on top"
    if {$nextWindow<$maxNumW} {
        .l2 configure -text "Selected :"
    } else {
        .l2 configure -text "Next window :"
    }
    if {[info exists slot2handle($nextWindow)]} {
        .b2 configure -text " Update " -state normal
    } else {
        .b2 configure -text " Capture "
        UpdateForegroundMode
    }
}


proc GetLogo {} {
    global imgObj70 vers inExe img_dir
    if {$inExe} {
        if {[catch {set imgObj70 [image create photo -file [file join $img_dir "WoWOpenBox70.png"]]} err]} {
            Debug "Didn't get logos: $err - falling back to https download"
        } else {
            Debug "In exe wob logo loaded"
            return ""
        }
    }
    if {[catch {set token [http::geturl "https://wowopenbox.org/WoWOpenBox70.png?v=$vers"]} err]} {
        WobError "WOB2027 network error" "Url fetch error $err"
        return $err
    }
    set body [http::data $token]
    if {[catch {set imgObj70 [image create photo -data $body]} err]} {
        WobError "WOB2027 logo error" "Logo error $err -:- $body"
        return "Invalid data $err $body"
    }
    return ""
}

proc GetOMBLogo {} {
    global imgOMB70 vers inExe img_dir
    if {[catch {set imgOMB70 [image create photo -file [file join $img_dir "OpenMultiBoxing70.png"]]} err]} {
        Debug "Didn't get logos: $err - falling back to https download"
    } else {
        Debug "In exe omb logo loaded"
        return ""
    }
    if {[catch {set token [http::geturl "https://openmultiboxing.org/OpenMultiBoxing70.png?v=$vers"]} err]} {
        WobError "WOB2027 network error" "Url fetch error $err"
        return $err
    }
    set body [http::data $token]
    if {[catch {set imgOMB70 [image create photo -data $body]} err]} {
        WobError "WOB2027 logo error" "Logo error $err -:- $body"
        return "Invalid data $err $body"
    }
    return ""
}


proc SwitchLogo {} {
    global skin imgObj70 imgOMB70
    if {$skin} {
        .logo configure -image $imgOMB70
        wm iconphoto . -default $imgOMB70
    } else {
        .logo configure -image $imgObj70
        wm iconphoto . -default $imgObj70
    }
    set skin [expr {1-$skin}]
}

set ourTitle "WOB2027"

proc UISetup {} {
    global imgObj70 vers stayOnTop pos windowSize settings \
         mouseFollow mouseRaise ourTitle skin bottomText
    wm title . $ourTitle
    # Get logo
    set err1 [GetLogo]
    set err2 [GetOMBLogo]
    if {$err1 != "" || $err2 != ""} {
        set txt "WoW\nOpenBox\nMultiboxing"
        if {$skin} {
            set txt "Opensource\nMulti\nBoxing"
        }
        grid [ttk::label .logo -text $txt] -row 1 -column 0 -rowspan 3
    } else {
        grid [ttk::label .logo] -row 1 -column 0 -rowspan 3 -pady 6 -padx 12
        bind .logo <ButtonPress> SwitchLogo
        SwitchLogo
    }
    # (row 0 is for the dark mode menu bar, MenuBarAppearance)
    set labelW 18
    grid [ttk::button .bH -text "Help" -width $labelW -command Help]  -row 1 -column 1
    tooltip .bH "Opens online help page"
    grid [ttk::button .bwl -text "Window Layout" -width $labelW -command WindowLayout] -row 2 -column 1
    tooltip .bwl "View or change the Window Layout"
    grid [ttk::button .b1  -text "Mirrors" -width $labelW -command MirrorsDialog] -row 3 -column 1
    tooltip .b1 "Live copies of an area of a game window\n(minimap, target frame...) anywhere on screen"
    # label width - enough to fit "-9999 -9999"
    set width 10
    grid [frame .sep1 -relief groove -borderwidth 2 -width 2 -height 2] -sticky ew -padx 4 -pady 4 -columnspan 2
    grid [ttk::label .l2 -text "Next window :" -anchor e] [entry .e1 -textvariable nextWindow -width $width] -padx 4 -sticky ew
    bind .e1 <FocusIn> [list focusIn %W]
    grid [ttk::label .l3 -text "Resize to" -anchor e] [entry .e2 -textvariable windowSize -width $width] -padx 4 -sticky ew
    grid [ttk::label .l4 -text "Move to" -anchor e] [entry .e3 -textvariable pos -width $width] -padx 4 -sticky ew
    # previewed in the Window Layout when it's open
    foreach e {.e2 .e3} {
        bind $e <Return> MainToLayout
        bind $e <FocusOut> MainToLayout
    }
    grid [ttk::checkbutton .csop -text "Wow window always on top" -variable stayOnTop -command MainStayOnTopToLayout] -columnspan 2
    grid [ttk::button .b2 -text " Capture " -command CaptureOrUpdate] -pady 5 -columnspan 2
    grid [listbox .lbw -height 6] -columnspan 2 -sticky ns
    bind .lbw <<ListboxSelect>> [list selectChanged %W]
    grid [ttk::checkbutton .cbCaptureFG -text "Capture using foreground window" -command UpdateForegroundMode -variable settings(captureForegroundWindow)] -columnspan 2
    UpdateForegroundMode
    grid [ttk::checkbutton .cboverlay -text "Show overlay" -variable settings(showOverlay) -command "OverlayUpdate; SaveSettings"] [ttk::button .cbocfg -text "Overlay config" -command OverlayConfig]
    tooltip .cbocfg "Opens the overlay config which let's you configure\nborder, color, positions, etc... for the overlay"

    grid [frame .sep2 -relief groove -borderwidth 2 -width 2 -height 2] -sticky ew -padx 4 -pady 4 -columnspan 2
    grid [ttk::label .l6 -text "🖰 Mouse settings:" -font WOBBold -anchor sw] -padx 4 -columnspan 2 -sticky w
    grid [ttk::checkbutton .mf -text "Focus follows mouse" -variable mouseFollow -command UpdateMouseFollow] -padx 4 -columnspan 2 -sticky w
#    grid [ttk::label .lmd -text "Delay (ms)"] [entry .emd -textvariable mouseDelay -width $width]  -padx 4 -sticky w
#    tooltip .emd "Focus follow mouse activation delay\nHit <Return> after change to take effect."
#    bind .emd <Return> UpdateMouseDelay
#    grid [frame .sep3 -relief groove -borderwidth 2 -width 2 -height 2] -sticky ew -padx 4 -pady 4 -columnspan 2
    grid [ttk::label .l_bottom -textvariable bottomText -justify center -anchor c] -padx 2 -columnspan 2
    bind .l_bottom <ButtonPress> [list CheckForUpdates 0]
    tooltip .l_bottom "Click to check for update from $vers"
    # the captured windows list
    grid rowconfigure . 10 -weight 1
    grid columnconfigure . 1 -weight 1
    UpdateHotkeyTexts
}

# Hotkey for display, e.g. [HK capture]
proc HK {name} {
    global settings
    HotkeyDisplay $settings(hk,$name)
}

# Texts showing hotkeys, updated when they change
proc UpdateHotkeyTexts {} {
    global settings
    tooltip .csop "Whether that window should be on top of others.\nThis can be changed at anytime for the current focused window\nusing the Hotkey: [HK stayOnTopToggle]"
    tooltip .b2 "Capture or update window\nHotkey: [HK capture]"
    tooltip .cbCaptureFG "Instead of capturing the game window by name\n($settings(game))\nif checked, capture the current foreground window\nFor this to work you must use the hotkey:\n[HK capture]\n\nUse the Game menu to turn this on"
    tooltip .cboverlay "Show/Hide the overlay info\nHotkey: [HK overlayToggle]"
    tooltip .mf "Toggle focus follow mouse mode\nHotkey: [HK focusFollowMouse]"
    if {[winfo exists .mbar.file]} {
        .mbar.file entryconfigure "Reset all windows*" -label "Reset all windows ([HK resetAll])"
        UpdateProfilesMenu
    }
}

proc UpdateForegroundMode {} {
    global settings
    if {$settings(captureForegroundWindow)} {
        .cbCaptureFG configure -state normal
        if {[string match "*Capture*" [.b2 configure -text]]} {
            .b2 configure -state disabled
        }
    } else {
        .b2 configure -state normal
        .cbCaptureFG configure -state disabled
    }
}

proc About {} {
    global vers inExe oldVersion
    set extra "(safe: one key press = one action in one game window, WOB can't send keys or clicks)"
    if {$inExe && [info exists oldVersion] && $oldVersion !=$vers} {
        set extra "Binary version $oldVersion\n$extra"
    }
    WobMessage -type ok -icon info -title "About WOB2027" \
            -message \
"WOB2027 $vers\n$extra\n\nFree, OpenSource, Safe, Rules compliant, Multiboxing Software\n\nLicensed under GPLv3 - No Warranty\nThe GNU General Public License does not permit incorporating this work into proprietary programs.\n\nhttps://openmultiboxing.org https://wowopenbox.org/\n\uA9 2025-2026 MooreaTv <moorea@ymail.com>"

}

#### Start of clipboard management ####
# A bit more secure than notepad clipboard copy/paste option

set clipboardValue {}

proc ClearClipboard {} {
    global clipboardValue
    Debug "Clearing clipboard!"
    set clipboardValue {}
    clipboard clear
    clipboard append -- ""
}

proc SetClipboard {} {
    global clipboardValue
    clipboard clear
    clipboard append -- $clipboardValue
}

proc ClipboardManager {} {
    global clipboardValue settings
    set tw .clip
    if {[winfo exists $tw]} {
        wm state $tw normal
        raise $tw
        return
    }
    toplevel $tw
    wm title $tw "WOB/OMB Secure Copy Paste"
    grid [ttk::label $tw.la -text "Secure text"] [entry $tw.e  -show "*" -textvariable clipboardValue -width 14] -padx 4 -sticky ew
    grid [ttk::button $tw.copy -width 14 -text "Copy" -command SetClipboard] [ttk::button $tw.clear -width 14 -text "Clear" -command ClearClipboard] -padx 4 -sticky ew
    tooltip $tw.copy "Copy hidden text"
    tooltip $tw.clear "Clear clipboard and hidden text"
    bind $tw.clear <Destroy> ClearClipboard
    grid [ttk::label $tw.help -text "Type in the entry box, only *s will show,\nClick Copy, then Ctrl-V as many times to paste,\nClose this popup or click Clear to erase."] -padx 4 -pady 6 -columnspan 2
    UpdateHandles
    focus $tw.e
    RememberGeometry $tw clipGeometry 1
}

# All the game windows are there: if it's open (or set to auto open), Secure Copy Paste and the main window come
# in front of them. Windows usually refuses to also give us the keyboard (the game had the last input): then no
# cursor blinking in the entry box, as the keys would still go to the game; click in it first.
proc ClipboardToFront {} {
    global settings ourWindowHandles
    if {!$settings(clipboardAtStart) && ![winfo exists .clip]} {
        return
    }
    ClipboardManager
    # when just created: shown before it's raised
    update idletasks
    if {[catch {
        foreach t {. .clip} {
            if {[wm state $t] ne "normal"} {
                continue
            }
            set wh [TopLevelWindow [twapi::tkpath_to_hwnd $t]]
            # already known as ours when PeriodicChecks sees it in front (UpdateHandles can need a retry, too late)
            set ourWindowHandles($wh) 1
            # above other apps' windows: HWND_TOPMOST then HWND_NOTOPMOST (see RaiseLayoutMirrors)
            twapi::SetWindowPos $wh {-1 HWND} 0 0 0 0 0x613
            twapi::SetWindowPos $wh {-2 HWND} 0 0 0 0 0x613
        }
        if {[Foreground $wh]} {
            focus .clip.e
        } else {
            Debug "Secure Copy Paste raised, without the keyboard"
            focus .clip
        }
    } err]} {
        Debug "Unable to bring Secure Copy Paste in front: $err"
    }
}

#### end of clipboard management ####

proc CloseAllGames {{andExit 0}} {
    global slot2handle slot2position nextWindow maxNumW
    set extraMsg ""
    if {$andExit} {
        set extraMsg " and Exit WOB/OMB"
    }
    set r [WobMessage -type yesno -title "Close All$extraMsg?" -icon warning -default no\
        -message "Are you sure you want to (force) close all the game windows$extraMsg?\n\nYou will lose all unsaved progress!"]
    if {$r!="yes"} {
        Debug "Close All not confirmed"
        return
    }
    Debug "Close all confirmed"
    foreach {n w} [array get slot2handle] {
        catch {twapi::close_window $w}
    }
    if {$andExit} {
        exit 0
    }
    # reset for recapture
    array unset slot2handle
    array unset slot2position
    .lbw delete 0 end
    set nextWindow 1
    set maxNumW 1
}

proc UpdateProfilesMenu {} {
    global settings
    set m2 .mbar.profile
    $m2 delete 0 end
    foreach p $settings(profiles) {
        $m2 add radiobutton -label $p -variable settings(profile) -command LoadProfile
    }
    $m2 add separator
    $m2 add command -label "Next profile ([HK nextProfile])" -command NextProfile
    $m2 add command -label "Previous profile ([HK previousProfile])" -command PreviousProfile
    $m2 add command -label "Profiles in rotation..." -command ProfileRotationDialog
    $m2 add separator
    $m2 add command -label "Refresh Profiles" -command RefreshProfiles
    if {[winfo exists .profileRotation]} {
        ProfileRotationDialog
    }
}

proc MenuSetup {} {
    global vers settings mouseRaise
    if {[winfo exists .mbar]} {
        return
    }

    menu .mbar -type menubar
    . configure -menu .mbar

    set m1 .mbar.file
    menu $m1 -tearoff 0
    .mbar add cascade -label File -menu $m1
    $m1 add command -label "New Profile..." -command NewProfile
    $m1 add command -label "Hotkeys..." -command HotkeysDialog
    $m1 add command -label "Mirrors..." -command MirrorsDialog
    $m1 add separator
    $m1 add command -label "Open settings folder" -command OpenSettingsFolder
    $m1 add command -label "Edit raw settings..." -command EditSettings
    $m1 add command -label "Save settings" -command SaveSettings
    $m1 add command -label "Reload settings" -command LoadSettings
    $m1 add separator
    $m1 add command -label "Clipboard copy/paster..." -command ClipboardManager
    $m1 add separator
    $m1 add command -label "Reset all windows ([HK resetAll])" -command ResetAll
    $m1 add separator
    $m1 add command -label "Close all games..." -command CloseAllGames
    $m1 add command -label "Close all games and Exit..." -command "CloseAllGames 1"
    $m1 add separator
    $m1 add command -label "Save and Exit" -command "SaveSettings; exit 0"
    $m1 add command -label "Exit" -command "exit 0"

    set mG .mbar.game
    menu $mG -tearoff 0
    .mbar add cascade -label Game -menu $mG
    foreach g $settings(games) {
        $mG add radiobutton -label $g -value $g -variable settings(game)
    }
    $mG add separator
    $mG add checkbutton -label "Add (capture focused window mode)" -variable settings(captureForegroundWindow) -command UpdateForegroundMode

    set m2 .mbar.profile
    menu $m2 -tearoff 0
    .mbar add cascade -label Profile -menu $m2
    UpdateProfilesMenu

    set m3 .mbar.options
    menu $m3 -tearoff 0
    .mbar add cascade -label Option -menu $m3
    $m3 add checkbutton -label "Swap hotkey also focuses" -variable settings(swapAlsoFocus)
    $m3 add checkbutton -label "Focus hotkey also foregrounds" -variable settings(focusAlsoFG)
    $m3 add checkbutton -label "Auto Capture Game windows" -variable settings(autoCapture)
    $m3 add checkbutton -label "Capture makes windows borderless" -variable settings(borderless)
    $m3 add checkbutton -label "Auto Kill \"$settings(autoKillName)\"" -variable settings(autoKillOn)
    $m3 add checkbutton -label "Mouse auto foreground window" -variable mouseRaise -command UpdateMouseRaise
    $m3 add checkbutton -label "Restore focus follow mouse on exit" -variable settings(mouseFocusOffAtExit)
    $m3 add checkbutton -label "Turn on focus follow mouse at startup" -variable settings(mouseFocusOnAtStart)
    $m3 add checkbutton -label "Auto open clipboard at startup" -variable settings(clipboardAtStart) -command {if {$settings(clipboardAtStart)} ClipboardManager}
    $m3 add separator
    $m3 add radiobutton -label "Auto reset focus to main: Off" -value 0 -variable settings(autoResetFocusToMain)
    $m3 add radiobutton -label "Auto reset focus to main: after 0.5 sec" -value 0.5 -variable settings(autoResetFocusToMain)
    $m3 add radiobutton -label "Auto reset focus to main: after 1 sec" -value 1 -variable settings(autoResetFocusToMain)
    $m3 add radiobutton -label "Auto reset focus to main: after 2 sec" -value 2 -variable settings(autoResetFocusToMain)
    $m3 add radiobutton -label "Auto reset focus to main: after 3 sec" -value 3 -variable settings(autoResetFocusToMain)
    $m3 add separator
    $m3 add checkbutton -label "Pause when mouse is outside windows" -variable settings(mouseOutsideWindowsPauses) \
        -command MirrorsRefreshAll
    $m3 add checkbutton -label "Focus back when mouse in game window" -variable settings(mouseInsideGameWindowFocuses)
    $m3 add separator
    foreach {v label} {auto "Appearance: same as Windows" light "Appearance: light" dark "Appearance: dark"} {
        $m3 add radiobutton -label $label -value $v -variable settings(appearance) -command "ApplyAppearance; SaveSettings"
    }

    menu .mbar.help -tearoff 0
    .mbar add cascade -label Help -menu .mbar.help
    .mbar.help add command -label "Online help..." -command Help
    .mbar.help add separator
    .mbar.help add command -label "Track mouse..." -command MouseTracking
    .mbar.help add separator
    .mbar.help add command -label "Get the newest binary release..." -command Releases
    .mbar.help add command -label "Check for update" -command [list CheckForUpdates 0]
    .mbar.help add command -label About -command About
    MenuBarAppearance
 }

proc MouseTracking {} {
    global settings mouseArea mouseCoords
    set tw .mouseTracking
    if {[winfo exists $tw]} {
        wm state $tw normal
        raise $tw
        StartStopMouseTrack
        return
    }
    toplevel $tw
    wm title $tw "WOB/OMB Mouse Tracking"
    RememberGeometry $tw mouseTrackingGeometry
    grid [ttk::button $tw.bml -width 14 -text "Track mouse" -command StartStopMouseTrack] [entry $tw.emt -textvariable mouseCoords -width 14] -padx 4 -sticky w
    tooltip $tw.bml "Start/Stop mouse tracking\nHotkey: [HK mouseTrack]"
    grid [ttk::label $tw.la -text "Coords in area"] [entry $tw.ema -textvariable mouseArea -width 14] -padx 4 -sticky w
    UpdateHandles
    StartStopMouseTrack
}


proc CheckAutoKill {} {
    global settings
    if {!$settings(autoKillOn)} {
        Debug "Auto kill is off"
        return
    }
    foreach p [twapi::get_process_ids -name $settings(autoKillName)] {
        set path [twapi::get_process_path $p]
        Debug "Killing $settings(autoKillName): $p ($path)"
        set newPath $path.bak
        if {[file exists $path]} {
            if {[catch {file rename -force $path $newPath} err]} {
                WobError "AutoKill rename error" "$err"
            }
            Debug "Renamed $path to $newPath"
        }
        Debug "Result: [twapi::end_process $p -wait 200 -force -exitcode -1]"
        # We could also delete it but... lets not for now
        #if {[file exists $newPath]} {
        #    file delete $newPath
        #    Debug "Deleted $newPath"
        #}
    }
}

proc ValidWindowSettingsN {n} {
    global settings
    expr {[info exists settings($n,posXY)]&&[info exists settings($n,size)]}
}

proc IsIn {x y n} {
    global settings
    if {![ValidWindowSettingsN $n]} {
        return false
    }
    lassign $settings($n,posXY) wx1 wy1
    lassign $settings($n,size) ww wh
    set wx2 [expr {$wx1+$ww}]
    set wy2 [expr {$wy1+$wh}]
    expr {$x>=$wx1 && $x<=$wx2 && $y>=$wy1 && $y <=$wy2}
}

proc CoordsIn {mouseCoords} {
    global settings
    lassign $mouseCoords x y
    for {set n 1} {$n<=$settings(numWindows)} {incr n 1} {
        if {[IsIn $x $y $n]} {
            return $n
        }
    }
    return 0
}

proc MouseIsIn {} {
    if {[catch {twapi::get_mouse_location} coords]} {
        # expected in lock screen etc
        #Debug "Can't get mouse coords: $coords"
        return 0
    }
    CoordsIn $coords
}

proc ShouldPause {} {
    if {[catch {twapi::get_mouse_location} coords]} {
        # expected in lock screen etc
        #Debug "Can't get mouse coords: $coords"
        return 1
    }
    lassign $coords x y
    set w [twapi::get_window_at_location $x $y]
    set isOurs [IsOurs $w]
    #Debug "For $x $y : $w : $isOurs"
    # mirrors count as game windows (the ones hidden while paused, MirrorsPaused, show again when the mouse
    # gets to them)
    if {$isOurs < 2 && [MirrorSpotAt $x $y]} {
        set isOurs 2
    }
    list [expr {$isOurs<2}] $isOurs
}

# Whether screen x,y is in the spot of a mirror: counts as in a game window (also the ones clicks go through,
# which the window under the mouse doesn't show)
proc MirrorSpotAt {x y} {
    global settings
    if {!$settings(mirrorsShown)} {
        return 0
    }
    set i 0
    foreach m $settings(mirrors) {
        if {[winfo exists .mirror$i] && ![catch {lassign [dict get $m geom] l t w h}]
                && $x >= $l && $x < $l+$w && $y >= $t && $y < $t+$h} {
            return 1
        }
        incr i
    }
    return 0
}


proc MouseArea {mouseCoords} {
    global settings
    set n [CoordsIn $mouseCoords]
    if {$n} {
        return "Window $n"
    } else {
        return "Not in 1-$settings(numWindows)"
    }
}

set isPaused 0
set uiForeground 0
set pauseSchedule {}

proc PeriodicChecks {} {
    global settings isPaused prevOL mouseFollow maxNumW pauseSchedule lastFocusWindow slot2handle lastForeground\
        uiForeground
    after cancel $pauseSchedule
    set pauseSchedule {}
    set freeSlot [FirstFreeSlot]
    if {$settings(autoCapture) && $freeSlot ne ""} {
        set w [FindGameWindow $freeSlot]
        if {$w != ""} {
            AutoCapture $w
        }
    }
    CheckWindowsExist
    set fgOurs 0
    set fgChanged 0
    # a game window back in front (click, Alt-Tab): so are the mirrored layout's mirrors
    if {![catch {twapi::get_foreground_window} fg] && $fg != ""} {
        set fgOurs [IsOurs $fg]
        set fgChanged [expr {![info exists lastForeground] || $fg ne $lastForeground}]
        if {$fgOurs == 3 && $fgChanged && [LayoutMirrored]} {
            RaiseLayoutMirrors
        }
        set lastForeground $fg
    }
    if {$settings(mouseWatchInterval)} {
        set pauseSchedule [after $settings(mouseWatchInterval) PeriodicChecks]
    }
    if {!$settings(mouseOutsideWindowsPauses)} {
        return
    }
    lassign [ShouldPause] shouldPause isOurs
    # One of our windows comes in front while the mouse is over a game window (Alt-Tab, hotkey): paused too,
    # else focus follows mouse gives the game window back at the next mouse move, and all our windows come
    # in front with it. Until another window is in front or the mouse leaves the game windows.
    if {$shouldPause || $fgOurs != 1} {
        set uiForeground 0
    } elseif {$fgChanged} {
        Debug "Our window $fg in front with the mouse in a game window"
        set uiForeground 1
        RaiseOurWindows $fg
    }
    if {$uiForeground} {
        set shouldPause 1
    }
    if {$shouldPause != $isPaused} {
        Debug "Change of window from $isPaused to $shouldPause"
        if {$shouldPause} {
            set prevOL 0
            # Windows' setting only: the checkbox keeps showing the user's choice
            if {$mouseFollow} {
                ApplyMouseFollow 0
            }
            if {$settings(showOverlay)} {
                OverlayToggle
                set prevOL 1
            }
            # can't seem to raise our own window...
        } else {
            Debug "Restoring $mouseFollow $prevOL"
            if {$mouseFollow} {
                ApplyMouseFollow 1
            }
            if {$prevOL} {
                set settings(showOverlay) 1
                OverlayUpdate
            }
            if {$isOurs==3 && $settings(mouseInsideGameWindowFocuses)} {
                Debug "Focusing back $lastFocusWindow"
                catch {Focus $slot2handle($lastFocusWindow)}
            }
        }
        set isPaused $shouldPause
        MirrorsRefreshAll
    }
    set isPaused $shouldPause
}

# Brings all our shown windows (not the borderless ones: overlays, mirrors) in front, keeping their order, the
# foreground one fg on top. Allowed: one of ours is the foreground window.
proc RaiseOurWindows {fg} {
    set fg [TopLevelWindow $fg]
    set fgWin {}
    foreach t [wm stackorder .] {
        if {[catch {
            if {[wm overrideredirect $t] || [wm state $t] ne "normal"} {
                continue
            }
            # (same as the ourWindowHandles keys)
            set wh [TopLevelWindow [twapi::tkpath_to_hwnd $t]]
        }]} {
            continue
        }
        if {$wh eq $fg} {
            set fgWin $wh
            continue
        }
        # HWND_TOP, SWP_NOSIZE|SWP_NOMOVE|SWP_NOACTIVATE|SWP_NOOWNERZORDER|SWP_NOSENDCHANGING
        catch {twapi::SetWindowPos $wh {0 HWND} 0 0 0 0 0x613}
    }
    if {$fgWin ne ""} {
        catch {twapi::SetWindowPos $fgWin {0 HWND} 0 0 0 0 0x613}
    }
}

# Every 200ms or so, notices closed game windows (e.g. so their mirrors go away)
set lastWindowsCheck 0
proc CheckWindowsExist {} {
    global slot2handle lastWindowsCheck
    set now [clock milliseconds]
    if {$now-$lastWindowsCheck < 200} {
        return
    }
    set lastWindowsCheck $now
    foreach {n wh} [array get slot2handle] {
        if {![twapi::window_exists $wh]} {
            Debug "WoW $n window is gone"
            WindowLost $n
        }
    }
    DesktopCheck
}

proc mouseTrack {} {
    global mouseTrackOn mouseCoords mouseArea
    set mouseCoords [twapi::get_mouse_location]
    set mouseArea [MouseArea $mouseCoords]
    set mouseTrackOn [after 100 mouseTrack]
}

# hey when you take this code, please be nice and add:
# I got this from MooreaTv at https://openmultiboxing.org/
proc BorderLess {w resize} {
    global savedWindowStyle
    set stL [twapi::get_window_style $w]
    if {![info exist savedWindowStyle($w)]} {
        # Used to restore style in Forget
        set savedWindowStyle($w) $stL
    }
    lassign $stL style exstyle
    # style &
    # ~(WS_CAPTION | WS_THICKFRAME)
    #   0x00C00000L  0x00040000L
    # exstyle &
    # ~(WS_EX_DLGMODALFRAME | WS_EX_WINDOWEDGE | WS_EX_CLIENTEDGE | WS_EX_STATICEDGE)
    #    0x00000001L          0x00000100L         0x00000200L       0x00020000L
    lassign [twapi::get_window_client_area_size $w] w1 h1
    Debug "Client area : $w1 x $h1"
    lassign [twapi::get_window_coordinates $w] x1 y1 x2 y2
    set w2 [expr {$x2-$x1}]
    set h2 [expr {$y2-$y1}]
    Debug "Size $x1 $y1 $x2 $y2 -> $w2 x $h2"
    twapi::set_window_style $w [expr {$style & ~ 0xc40000}] [expr {$exstyle & ~ 0x20301}]
    if {$resize} {
        twapi::resize_window $w $w1 $h1
        twapi::resize_window $w $w2 $h2
    }
}

proc StartStopMouseTrack {} {
    global mouseTrackOn
    if {$mouseTrackOn != ""} {
        Debug "Stopping mouse tracking"
        . configure -cursor arrow
        after cancel $mouseTrackOn
        set mouseTrackOn ""
        .mouseTracking.bml configure -text "Track mouse"
    } else {
        Debug "Starting mouse tracking"
        . configure -cursor crosshair
        mouseTrack
        .mouseTracking.bml configure -text "Stop tracking"
    }
}

proc focusIn {w args} {
    global nextWindow maxNumW
    Debug "got focusIn $w $args"
    if {[.lbw curselection]==""} {
        # only reset if there was a selection otherwise changing windows
        # top window clears it
        return
    }
    .lbw selection clear 0 end
    selectChanged .lbw "from focus $w"
    set nextWindow $maxNumW
}

proc CheckWindow {cmd n} {
    global slot2handle slot2position settings
    if {![catch $cmd err]} {
        Debug "Ok $cmd for $n"
        return
    }
    Debug "Error processing $cmd for $n: $err"
    WindowLost $n
}

proc WindowLost {n} {
    global slot2handle slot2position
    if {[info exists slot2handle($n)]} {
        set w slot2handle($n)
        unset slot2handle($n)
        UpdateHandles
    }
    # main gone in the mirrored layout (would show whichever window was under it): window 1,
    # that was swapped into the lost window's position, goes back to main
    if {$n != 1 && [info exists slot2position($n)] && $slot2position($n) == 1 && [info exists slot2handle(1)]
            && [LayoutMirrored]} {
        Debug "Main WoW $n lost, back to WoW 1"
        SetAsMain 1
    }
    .b2 configure -text " Capture "
    UpdateForegroundMode
    set n0 [expr {$n-1}]
    .lbw delete $n0
    .lbw insert $n0 " WoW $n (lost)"
}

proc selectChanged {w args} {
    global nextWindow maxNumW slot2handle
    set sel [$w curselection]
    Debug "got selectChanged $w $args: $sel - nextWindow $nextWindow max $maxNumW"
    if {$sel == "" } {
        bind $w <3> {}
        return
    }
    set nextWindow [expr {$sel+1}]
    bind $w <3> [list ContextMenu $nextWindow %X %Y]
    if {![info exists slot2handle($nextWindow)]} {
        Debug "Not (yet/anymore) a window $nextWindow"
        #.b2 configure -text " Capture "
        return
    }
    # Not foreground, just focus
    CheckWindow [list FocusN $nextWindow false] $nextWindow
    set n0 [expr {$nextWindow-1}]
    .lbw see $n0
    .lbw selection set $n0
}

proc ContextMenu {n x y} {
    Debug "In context for $n"
    catch {destroy .ctx}
    menu .ctx -tearoff 0
    .ctx add command -label "Forget WoW $n..." -command [list Forget $n]
    WobPopup .ctx $x $y
}

proc Forget {n} {
    global slot2handle slot2position settings savedWindowStyle forgottenSlot
    if {![info exists slot2handle($n)]} {
        Debug "Nothing to forget for $n"
        return
    }
    set wh $slot2handle($n)
    set forgottenSlot($wh) $n
    if {$n != 1 && [info exists slot2position($n)] && $slot2position($n) == 1 && [info exists slot2handle(1)]
            && [LayoutMirrored]} {
        # main in the mirrored layout (it would stay on top of the others): window 1 goes back to main first
        SetAsMain 1
    }
    catch {Rename $wh $settings(game)}
    unset slot2handle($n)
    UpdateHandles
    .b2 configure -text " Capture "
    UpdateForegroundMode
    set n0 [expr {$n-1}]
    .lbw delete $n0
    .lbw insert $n0 " WoW $n (removed)"
    if {[info exists savedWindowStyle($wh)]} {
        # this would require a resize as well for the game to pickup the change
        # but this is "forget" so... that's enough we get back a title and resize
        # if the user which to move the window out of wob/omb
        lassign $savedWindowStyle($wh) st exst
        catch {twapi::set_window_style $wh $st $exst}
    }
}

# --- utilities ---

proc GetHeight {} {
    global windowSize
    regsub -all {[^-0-9]+} $windowSize " " windowSize
    lindex $windowSize 1
}
proc GetWidth {} {
    global windowSize
    regsub -all {[^-0-9]+} $windowSize " " windowSize
    lindex $windowSize 0
}

proc GetX {} {
    global pos
    regsub -all {[^-0-9]+} $pos " " pos
    lindex $pos 0
}

proc GetY {} {
    global pos
    regsub -all {[^-0-9]+} $pos " " pos
    lindex $pos 1
}

# --- Windows API: https://twapi.magicsplat.com/v4.4/ui.html

# freeSlot: for auto capture into that window number, skips forgotten windows unless it's lower
# than the one they were forgotten from (Forget WoW 3 with 1 lost: it becomes WoW 1)
proc FindGameWindow {{freeSlot ""}} {
    global settings forgottenSlot
    # consider doing exact match with ^ $ or...
    set wList [twapi::find_windows -match string -text "$settings(game)" -visible true]
    set minTime 0
    set minW ""
    foreach w $wList {
        if {$freeSlot ne "" && [info exists forgottenSlot($w)] && $freeSlot >= $forgottenSlot($w)} {
            continue
        }
        if {[catch {twapi::get_window_process $w} pid]} {
            Debug "Api error for get_window_process $w: $pid"
            continue
        }
        set info [twapi::get_process_info $pid -name -createtime]
        set exe [lindex $info 1]
        set time [lindex $info 3]
        Debug "Game $w pid $w exe $exe time $time"
        if {[lsearch -exact $settings(dontCaptureList) $exe]!=-1} {
            Debug "Not capturing $exe $w found in $settings(dontCaptureList)"
            continue
        }
        if {$minTime==0 || $time<$minTime} {
            set minTime $time
            set minW $w
        }
    }
    if {$minW != ""} {
        Debug "Found first started w $minW : $minTime"
    }
    return $minW
}

#proc Resize {w width height} {
#    Debug "Resizing $w to $width x $height"
#    twapi::resize_window $w $width $height
#}

proc Rename {w name} {
    twapi::set_window_text $w $name
}

#proc Move {w x y} {
#    Debug "Moving $w to $x , $y"
#    twapi::move_window $w $x $y
#}

proc MoveAndResize {w x y width height} {
    # Exact best flags to be determined but this seems a first optimization
    twapi::SetWindowPos $w 0 $x $y $width $height 0x6604
}

proc FindExisting {} {
    global settings SETTINGS_BASE nextWindow
    # do +1 just in case there is one more than last save
    set firstMissing 0
    for {set n 1} {$n<=$settings(numWindows)+1} {incr n 1} {
        set wname "WoW $n"
        set wl [twapi::find_windows -match regexp -text "^$wname\$" -visible true]
        if {$wl eq {}} {
            if {!$firstMissing} {
                set firstMissing $n
            }
            Debug "WoW $n not found, skipping"
            continue
        }
        lassign $wl w
        Debug "found WoW $n! : $wl : $w"
        if {$settings(numWindows)==0} {
            WobError "WOB2027 missing settings error" \
                "You have existing WOB 1... window(s) but empty settings, please copy your settings file ($SETTINGS_BASE) from your old location (or exit Wow 1)"
            exit 1
        }
        updateListBox $n $w $wname
        UpdateN $n
    }
    if {[LayoutMirrored]} {
        # all at the main position: whichever was on top (main when we exited) goes under WoW 1
        StackUnderMain
    }
    if {$firstMissing} {
        set nextWindow $firstMissing
    }
    CheckAutoKill
}

array set lastSOT {}

proc SetStayOnTop {wh top} {
    global settings lastSOT
    if {[info exists lastSOT($wh)] && $lastSOT($wh)==$top} {
        Debug "Same StayOnTop $top for $wh, skipping."
        return 0
    }
    set lastSOT($wh) $top
    if {$top} {
        Debug "Setting stay on top for $wh"
        twapi::set_window_zorder $wh toplayer
        return 1
    } else {
        Debug "Clearing stay on top for $wh"
        twapi::set_window_zorder $wh bottomlayer
        return 0
    }
}

array set lastUpdate {}

proc Update {wh x y w h top} {
    global lastUpdate
    set ret 0
    # Clear stay on top first
    if {$top==0} {
        SetStayOnTop $wh 0
    }
    if {[info exists lastUpdate($wh)]} {
        set lu $lastUpdate($wh)
    } else {
        set lu {}
    }
    set new [list $x $y $w $h $top]
    if {$lu != $new} {
        MoveAndResize $wh $x $y $w $h
    }
    set lastUpdate($wh) $new
    # Return if we raised that window (for overlay)
    # Set stay on top last
    if {$top} {
        set ret [SetStayOnTop $wh 1]
    }
    return $ret
}

proc Focus {wh} {
    twapi::set_focus $wh
}

proc Foreground {wh} {
    twapi::set_foreground_window $wh
}
proc Help {} {
    global vers
    twapi::shell_execute -path https://wowopenbox.org/help?v=$vers
}

proc Releases {} {
    global vers inStore
    if {[info exists inStore] && $inStore} {
        # the Store installs the new binaries
        StorePage
        return
    }
    twapi::shell_execute -path https://github.com/WowOpenBox/WowOpenBox/releases?v=$vers
}

# WOB's page in the Microsoft Store app, with its Update button when there's one
proc StorePage {} {
    twapi::shell_execute -path ms-windows-store://pdp/?ProductId=9P57VRK9036Q
}

proc EditSettings {} {
    global settings
    Debug "Edit settings requested, first saving and then opening editor"
    SaveSettings
    twapi::shell_execute -path notepad.exe -params [ProfileFileName $settings(profile)]
    ReloadReminder [ProfileFileName $settings(profile)]
}

# While the raw settings are edited: the file and a button to reload it once saved in the editor
proc ReloadReminder {pf} {
    set tw .reloadReminder
    if {![winfo exists $tw]} {
        toplevel $tw
        wm title $tw "WOB Edit raw settings"
        wm resizable $tw 0 0
        RememberGeometry $tw reloadReminderGeometry
        grid [ttk::label $tw.l -justify left] -columnspan 2 -padx 8 -pady 6 -sticky w
        grid [ttk::button $tw.reload -text "Reload settings" -command "LoadSettings; destroy $tw"] \
            [ttk::button $tw.close -text "Close" -command [list destroy $tw]] -padx 8 -pady 6
        UpdateHandles
    }
    $tw.l configure -text "Editing\n[file nativename $pf]\n\nOnce you saved your changes in the editor,\nclick Reload settings to use them."
    wm state $tw normal
    raise $tw
}

# The folder with the settings files (Documents\WowOpenBox for the Store version, with the launch .bat files)
proc OpenSettingsFolder {} {
    global app_dir
    set dir [file nativename $app_dir]
    if {[catch {twapi::shell_execute -path $dir} err]} {
        Debug "Opening $dir failed: $err"
        clipboard clear
        clipboard append $dir
        WobError "WOB2027 folder error" \
            "Unable to open ($err)\n\n$dir\n\nThat path is now in the clipboard: paste it in the address bar of File Explorer."
    }
}

# Hotkeys
proc HandleHotKey {msg cb} {
    global hotkeyOk
    Debug "Hotkey ok=$hotkeyOk for $msg - $cb"
    if $hotkeyOk $cb
}

if {![info exists allHotKeys]} {
    set allHotKeys {}
}
# hotkeyFailed(settings key) -> description, for the hotkeys that couldn't be registered
array set hotkeyFailed {}

# Global hotkeys: settings key, description (also shown in the Hotkeys dialog) and command
# (per window ones are hk<n>,focus and hk<n>,swap, see RegisterPerWindowHotkey)
set hotkeyList {
    hk,capture "Capture" CaptureOrUpdate
    hk,focusNextWindow "Focus next window" FocusNextWindow
    hk,focusPreviousWindow "Focus previous window" FocusPreviousWindow
    hk,swapNextWindow "Swap next window" SwapNextWindow
    hk,swapPreviousWindow "Swap previous window" SwapPreviousWindow
    hk,focusMain "Focus main window" FocusMain
    hk,focusFollowMouse "Focus follow mouse toggle" FocusFollowMouseToggle
    hk,stayOnTopToggle "Always on top toggle" StayOnTopToggle
    hk,overlayToggle "Overlay toggle" OverlayToggle
    hk,resetAll "Reset all windows to saved positions" ResetAll
    hk,nextProfile "Next profile" NextProfile
    hk,previousProfile "Previous profile" PreviousProfile
    hk,mouseTrack "Start/Stop mouse tracking" MouseTracking
    hk,mirrorsToggle "Show/hide mirrors" MirrorsToggle
    hk,mirrorsEdit "Mirrors edit mode toggle" MirrorsEditToggle
}

proc RegisterAllHotkeys {} {
    global maxNumW slot2handle hotkeyList
    UnregisterHotkeys
    foreach {var msg callback} $hotkeyList {
        RegisterHotkey $msg $var $callback
    }
    for {set n 1} {$n < $maxNumW} {incr n} {
        if {[info exists slot2handle($n)]} {
            RegisterPerWindowHotkey $n "WoW $n"
        }
    }
}

# Returns {modifiersMask vk} (MOD_ALT 1, MOD_CONTROL 2, MOD_SHIFT 4, MOD_WIN 8) for a hotkey
# like Ctrl-Shift-F1 or Ctrl-0xC0, or empty if not understood
proc HotkeyToModsVk {hk} {
    twapi::_init_vk_map
    set mods 0
    set parts [split $hk "-"]
    foreach m [lrange $parts 0 end-1] {
        switch -nocase -- $m {
            ctrl - control {set mods [expr {$mods|2}]}
            alt - menu {set mods [expr {$mods|1}]}
            shift {set mods [expr {$mods|4}]}
            win - lwin - rwin {set mods [expr {$mods|8}]}
            default {return}
        }
    }
    set k [lindex $parts end]
    # same order as twapi::register_hotkey: 1 is the key, not the code 1
    if {[string length $k] == 1} {
        lassign [twapi::VkKeyScan $k] x vk
    } elseif {[string is integer -strict $k]} {
        set vk [expr {$k}]
    } elseif {[info exists twapi::vk_map([string toupper $k])]} {
        set vk [expr [lindex $twapi::vk_map([string toupper $k]) 0]]
    } else {
        return
    }
    list $mods $vk
}

# Currently held modifiers as RegisterHotKey's MOD_ALT 1 | MOD_CONTROL 2 | MOD_SHIFT 4 | MOD_WIN 8
proc HeldModifiersMask {} {
    set mask 0
    foreach {vk bit} {0x12 1 0x11 2 0x10 4 0x5B 8 0x5C 8} {
        # high bit is "currently down" (low bit is "pressed since last call")
        if {[twapi::GetAsyncKeyState $vk] & 0x8000} {
            set mask [expr {$mask | $bit}]
        }
    }
    return $mask
}

proc RegisterHotkey {msg var callback} {
    global settings allHotKeys hotkeyFailed
    set hk $settings($var)
    Debug "RegisterHotkey $hk $msg $var $callback"
    if {$hk == ""} {
        # #71 if hotkey is empty, skip it
        return
    }
    if {[catch {twapi::register_hotkey $hk [list HandleHotKey $msg $callback]} err]} {
        puts "hotkey error $hk for $msg: $err"
        set hotkeyFailed($var) $msg
        HotkeyConflict
    } else {
        lappend allHotKeys $err
    }
}

# --- Hotkeys dialog: click a hotkey then press the new key combination, right click clears it

# Hotkey (as in settings and for twapi::register_hotkey) for a modifiers mask and virtual key code,
# e.g. Ctrl-Shift-F1, or Ctrl-0xC0 when the key has no name
proc HotkeyName {mods vk} {
    set vk [expr {$vk}]
    set name ""
    foreach {bit m} {2 Ctrl 4 Shift 1 Alt 8 Win} {
        if {$mods & $bit} {
            append name "$m-"
        }
    }
    set names {8 {BACKSPACE BACK} 9 TAB 13 {ENTER RETURN} 19 PAUSE 27 {ESC ESCAPE} 32 SPACE
        33 {PGUP PRIOR} 34 {PGDN NEXT} 35 END 36 HOME 37 LEFT 38 UP 39 RIGHT 40 DOWN 45 {INSERT INS}
        46 {DELETE DEL} 106 MULTIPLY 107 ADD 109 SUBTRACT 110 DECIMAL 111 DIVIDE 144 NUMLOCK 145 {SCROLL SCROLLLOCK}}
    set keys {}
    if {($vk >= 0x30 && $vk <= 0x39) || ($vk >= 0x41 && $vk <= 0x5A)} {
        set keys [list [format %c $vk]]
    } elseif {$vk >= 0x70 && $vk <= 0x87} {
        set keys [list F[expr {$vk - 0x6F}]]
    } elseif {$vk >= 0x60 && $vk <= 0x69} {
        set keys [list NUMPAD[expr {$vk - 0x60}]]
    } elseif {[dict exists $names $vk]} {
        set keys [dict get $names $vk]
    }
    # first name that parses back to the same key (layouts, twapi names)
    foreach k $keys {
        if {[HotkeyToModsVk $name$k] eq [list $mods $vk]} {
            return $name$k
        }
    }
    return [format "%s0x%02X" $name $vk]
}

# Hotkey as shown to users: Ctrl-0xC0 is Ctrl-~ (twapi only takes the code for punctuation keys)
proc HotkeyDisplay {hk} {
    # (192 too: multi digit numbers are key codes, as typed in the settings file)
    if {![regexp {^((?:[^-]+-)*)(0[xX][0-9a-fA-F]+|[0-9]{2,})$} $hk all mods vk]} {
        return $hk
    }
    # character of that key in the current keyboard layout (MAPVK_VK_TO_CHAR), high bit is dead keys
    set c [expr {[twapi::MapVirtualKey $vk 2] & 0xFFFF}]
    if {$c <= 32} {
        return $hk
    }
    set c [format %c $c]
    if {$c eq "`"} {
        # the US keyboard "~ key"
        set c "~"
    }
    return $mods$c
}

# Problem with a hotkey, if any: "modifierOnly" (Shift alone never triggers) or "noModifier" (~ alone
# triggers from every program, and can't be typed in them while WOB runs; except keys nobody types)
proc HotkeyProblem {hk} {
    lassign [HotkeyToModsVk $hk] mods vk
    if {$vk eq ""} {
        return
    }
    if {$vk in {16 17 18 91 92 160 161 162 163 164 165}} {
        return modifierOnly
    }
    # F13-F24, Pause, Scroll Lock, browser and media keys
    if {$mods == 0 && !(($vk >= 0x7C && $vk <= 0x87) || $vk in {19 145} || ($vk >= 0xA6 && $vk <= 0xB7))} {
        return noModifier
    }
}

proc HotkeyLabel {var} {
    global hotkeyList
    if {[regexp {^hk(\d+),(focus|swap)$} $var all n what]} {
        return "[string totitle $what] window $n"
    }
    foreach {v msg cb} $hotkeyList {
        if {$v eq $var} {
            return $msg
        }
    }
    return $var
}

# Shows the Hotkeys dialog (once, after the current registrations) when some couldn't be registered
set hotkeyConflictPending 0
proc HotkeyConflict {} {
    global hotkeyConflictPending
    if {!$hotkeyConflictPending} {
        set hotkeyConflictPending 1
        after idle {set hotkeyConflictPending 0; HotkeysDialog}
    }
}

# Settings key being captured, if any
set hotkeyCapture ""
# Hotkeys dialog message about the last change
set hotkeyNote ""
# Hotkeys before each change made since the dialog opened, for Undo
set hotkeyUndo {}
# Hotkeys defaults, for Restore defaults
array set hotkeyDefaults {}

proc HotkeysDialog {} {
    global hotkeyList hotkeyButtons maxNumW settings hotkeyUndo
    set tw .hotkeys
    if {![winfo exists $tw]} {
        toplevel $tw
        wm title $tw "WOB Hotkeys"
        wm resizable $tw 0 0
        RememberGeometry $tw hotkeysGeometry
        wm protocol $tw WM_DELETE_WINDOW {HotkeysDialogClose 1}
        ttk::style configure WobHotkeyFailed.TButton -foreground red
        # (orange: works, but maybe not what the user wants)
        ttk::style configure WobHotkeyWarn.TButton -foreground #E07000
        ttk::style configure WobHotkeyCapture.TButton -font WOBBold
        array unset hotkeyButtons
        set hotkeyUndo {}
        bind $tw <Control-z> HotkeysUndo
        grid [ttk::label $tw.l -text "Click a hotkey then press the new key combination (Esc cancels), right click clears it."] \
            -columnspan 2 -padx 8 -pady 4 -sticky w
        grid [ttk::labelframe $tw.g -text "General"] [ttk::labelframe $tw.w -text "Windows"] -padx 8 -sticky nsew
        set row 0
        foreach {var msg cb} $hotkeyList {
            grid [ttk::label $tw.g.l$row -text $msg] [HotkeyButton $tw.g.b$row $var] -padx 4 -pady 1 -sticky w
            incr row
        }
        grid x [ttk::label $tw.w.hf -text "Focus"] [ttk::label $tw.w.hs -text "Swap"] -padx 4
        set num 12
        while {[info exists settings(hk[expr {$num+1}],focus)] || [info exists settings(hk[expr {$num+1}],swap)] || $num < $maxNumW-1} {
            incr num
        }
        for {set n 1} {$n <= $num} {incr n} {
            grid [ttk::label $tw.w.l$n -text "Window $n"] [HotkeyButton $tw.w.f$n hk$n,focus] [HotkeyButton $tw.w.s$n hk$n,swap] \
                -padx 4 -pady 1 -sticky w
        }
        grid [ttk::label $tw.status -foreground red -wraplength 700] -columnspan 2 -padx 8 -pady {4 0} -sticky ew
        grid [ttk::label $tw.warn -foreground #E07000 -wraplength 700] -columnspan 2 -padx 8 -pady {4 0} -sticky ew
        # wrap at the window width (set by the hotkeys frames)
        bind $tw.status <Configure> {%W configure -wraplength %w}
        bind $tw.warn <Configure> {%W configure -wraplength %w}
        grid [ttk::frame $tw.b] -columnspan 2 -pady 6
        # (only now: its row would be reused, see HotkeysDialogRefresh)
        grid remove $tw.warn
        pack [ttk::button $tw.b.undo -text "Undo" -command HotkeysUndo] \
            [ttk::button $tw.b.def -text "Restore defaults" -command HotkeysDefaults] \
            [ttk::button $tw.b.close -text Close -command HotkeysDialogClose] -side left -padx 4
        tooltip $tw.b.undo "Undo the last change (Ctrl-Z)\nrepeat to go back to the hotkeys as they were when this window opened"
        UpdateHandles
    }
    HotkeysDialogRefresh
    wm state $tw normal
    raise $tw
}

proc HotkeyButton {b var} {
    global hotkeyButtons
    ttk::button $b -width -20 -command [list HotkeyCapture $var]
    bind $b <Button-3> [list HotkeySet $var ""]
    # while capturing, keys (Tab, Alt, Space...) don't do their usual thing
    bind $b <KeyPress> "if {\[HotkeyKey [list $var] %k\]} break"
    bind $b <KeyRelease> "if {\$hotkeyCapture eq {$var}} break"
    bind $b <FocusOut> [list HotkeyCaptureEnd $var]
    set hotkeyButtons($var) $b
    return $b
}

proc HotkeysDialogRefresh {} {
    global settings hotkeyButtons hotkeyFailed hotkeyCapture hotkeyNote hotkeyUndo
    if {![winfo exists .hotkeys]} {
        return
    }
    array set problems {modifierOnly {} noModifier {}}
    foreach var [lsort -dictionary [array names hotkeyButtons]] {
        set b $hotkeyButtons($var)
        set hk [expr {[info exists settings($var)] ? $settings($var) : ""}]
        set p [expr {$hk eq "" ? "" : [HotkeyProblem $hk]}]
        set hk [HotkeyDisplay $hk]
        if {$p ne ""} {
            lappend problems($p) "[HotkeyLabel $var] ($hk)"
        }
        if {$var eq $hotkeyCapture} {
            $b configure -text "Press keys..." -style WobHotkeyCapture.TButton
        } elseif {[info exists hotkeyFailed($var)] || $p eq "modifierOnly"} {
            $b configure -text $hk -style WobHotkeyFailed.TButton
        } elseif {$p eq "noModifier"} {
            $b configure -text $hk -style WobHotkeyWarn.TButton
        } else {
            $b configure -text $hk -style TButton
        }
    }
    set status $hotkeyNote
    set failed {}
    foreach var [lsort [array names hotkeyFailed]] {
        lappend failed "$hotkeyFailed($var) ([HotkeyDisplay $settings($var)])"
    }
    if {[llength $failed]} {
        lappend status "Hotkeys in red are already used by another application: [join $failed {, }]." \
            "Click them to pick different keys."
    }
    if {[llength $problems(modifierOnly)]} {
        lappend status "Hotkeys in red with only Ctrl, Alt, Shift or Win never work, add a key: [join $problems(modifierOnly) {, }]."
    }
    # (space: keeps the one line height when empty)
    .hotkeys.status configure -text [expr {[llength $status] ? [join $status "\n"] : " "}]
    if {[llength $problems(noModifier)]} {
        .hotkeys.warn configure -text "Hotkeys in orange have no Ctrl, Alt, Shift or Win: they also trigger while typing in\
            other programs, and that key can't be typed anywhere else while WOB runs: [join $problems(noModifier) {, }]."
        grid .hotkeys.warn
    } else {
        grid remove .hotkeys.warn
    }
    .hotkeys.b.undo state [expr {[llength $hotkeyUndo] ? "!disabled" : "disabled"}]
}

proc HotkeyCapture {var} {
    global hotkeyCapture hotkeyOk hotkeyButtons hotkeyNote
    if {$hotkeyCapture eq $var} {
        # clicking again cancels
        HotkeyCaptureEnd
        return
    }
    if {$hotkeyCapture eq ""} {
        # so our current hotkeys reach the dialog instead of triggering
        UnregisterHotkeys
        set hotkeyOk 0
    }
    set hotkeyNote ""
    set hotkeyCapture $var
    focus $hotkeyButtons($var)
    HotkeysDialogRefresh
}

proc HotkeyCaptureEnd {{var ""}} {
    global hotkeyCapture hotkeyOk
    if {$hotkeyCapture eq "" || ($var ne "" && $var ne $hotkeyCapture)} {
        return
    }
    set hotkeyCapture ""
    set hotkeyOk 1
    RegisterAllHotkeys
    HotkeysDialogRefresh
}

# Returns 1 when the key was for the capture
proc HotkeyKey {var vk} {
    global hotkeyCapture
    if {$hotkeyCapture ne $var} {
        return 0
    }
    # modifiers alone: wait for the actual key
    if {$vk in {16 17 18 91 92 160 161 162 163 164 165}} {
        return 1
    }
    set mods [HeldModifiersMask]
    if {$vk == 0x1B && $mods == 0} {
        HotkeyCaptureEnd
        return 1
    }
    set hk [HotkeyName $mods $vk]
    Debug "Hotkey capture for $var: vk $vk mods $mods -> $hk"
    HotkeySet $var $hk
    return 1
}

proc HotkeySet {var hk} {
    global settings hotkeyCapture hotkeyNote
    set hotkeyNote {}
    set before [HotkeysSnapshot]
    set combo [HotkeyToModsVk $hk]
    if {$combo ne ""} {
        # like the WoW key bindings: taking a key unbinds it from the other hotkey
        foreach other [array names settings hk*,*] {
            if {$other ne $var && $settings($other) ne "" && [HotkeyToModsVk $settings($other)] eq $combo} {
                Debug "Hotkey $hk cleared from $other"
                set settings($other) ""
                lappend hotkeyNote "[HotkeyDisplay $hk] was used by [HotkeyLabel $other], now cleared."
            }
        }
    }
    Debug "Hotkey $var set to \"$hk\""
    set settings($var) $hk
    HotkeysUndoPush $before
    HotkeysChanged
}

# (can be undone so no confirmation)
proc HotkeysDefaults {} {
    global settings hotkeyDefaults hotkeyNote
    set before [HotkeysSnapshot]
    array unset settings hk*,*
    array set settings [array get hotkeyDefaults]
    set hotkeyNote {}
    HotkeysUndoPush $before
    HotkeysChanged
}

proc HotkeysSnapshot {} {
    global settings
    lsort -stride 2 [array get settings hk*,*]
}

proc HotkeysUndoPush {before} {
    global hotkeyUndo
    if {$before ne [HotkeysSnapshot]} {
        lappend hotkeyUndo $before
    }
}

proc HotkeysUndo {} {
    global settings hotkeyUndo hotkeyNote
    if {![llength $hotkeyUndo]} {
        return
    }
    array set before [lindex $hotkeyUndo end]
    set hotkeyUndo [lrange $hotkeyUndo 0 end-1]
    set changes {}
    foreach var [lsort -unique -dictionary [concat [array names settings hk*,*] [array names before]]] {
        set old [expr {[info exists before($var)] ? $before($var) : ""}]
        set cur [expr {[info exists settings($var)] ? $settings($var) : ""}]
        if {$old ne $cur} {
            lappend changes "[HotkeyLabel $var] back to [expr {$old eq "" ? "none" : [HotkeyDisplay $old]}]"
        }
    }
    Debug "Hotkeys undo: $changes"
    if {[llength $changes] > 3} {
        set hotkeyNote [list "Undone: [llength $changes] hotkeys restored."]
    } else {
        set hotkeyNote [list "Undone: [join $changes {, }]."]
    }
    array unset settings hk*,*
    array set settings [array get before]
    HotkeysChanged
}

proc HotkeysChanged {} {
    global hotkeyCapture
    SaveSettings
    UpdateHotkeyTexts
    if {$hotkeyCapture ne ""} {
        HotkeyCaptureEnd
    } else {
        RegisterAllHotkeys
        HotkeysDialogRefresh
    }
}

proc HotkeysDialogClose {{fromWm 0}} {
    global hotkeyCapture
    if {$fromWm && $hotkeyCapture ne ""} {
        # e.g. Alt-F4 being captured
        return
    }
    HotkeyCaptureEnd
    destroy .hotkeys
}

proc FindOtherCopy {} {
    global ourTitle
    set wList [twapi::find_windows -match regexp -text "^$ourTitle\$"]
    foreach w $wList {
        UpdateOurWindowHandles
        if {![IsOurs $w]} {
            catch {twapi::flash_window $w -count 3} err
            puts "Found another window of ours. Flashed it. $err"
            WobError "WOB2027 duplicate error" \
                 "Another copy of WOB is running, please exit it before starting a new one (or hotkeys will conflict)."
            catch {Foreground $w; Focus $w; twapi::flash_window $w -count 3} err
            puts "Bring other window in focus. $err"
            exit 1
        }
    }
    # Check for processes too (Issue #131)
    set pList [twapi::get_process_ids -glob -name "OpenMultiBoxing-v*.exe"]
    # also the WOB2025 ones
    lappend pList {*}[twapi::get_process_ids -glob -name "WOB20*-v*.exe"]
    set ll [llength $pList]
    if {$ll>1} {
        set r [WobMessage -type yesno -title "Kill older instances" -icon warning -default yes\
        -message "Found $ll copies of WOB/OMB process, want to kill them to avoid hotkey binding errors?"]
        if {$r=="yes"} {
            Debug "Kill extra confirmed"
            set ours [twapi::get_current_process_id]
            foreach p $pList {
                if {$p==$ours} {
                    Debug "Not killing ourselves ($p)"
                } else {
                    Debug "Killing $p: [twapi::end_process $p -wait 200 -force -exitcode -1]"
                }
            }
        }
    }
}
# ---

# wow windows handles for each slot (slot#)
array set slot2handle {}
# wow windows handle slots - on screen/current position
array set slot2position {}

proc FocusN {n fg {update 1}} {
    global slot2handle slot2position focusWindow lastFocusWindow settings
    if {[info exists slot2handle($n)]} {
        FocusNinternal $n $fg
    } else {
        Debug "FocusN $n called but no such window"
    }
    set lastFocusWindow $n
    if {$update} {
        set focusWindow $n
    }
}

proc FocusNinternal {n fg} {
    global slot2handle slot2position lastFocusWindow settings mouseFollow
    set wh $slot2handle($n)
    set p $slot2position($n)
    Debug "FocusN $n called, at position $p - fg is $fg"
    set alsoFG [expr {$fg && $settings(focusAlsoFG)}]
    if {$alsoFG && !$mouseFollow} {
        # activating it also gives it the keys, while set_focus waits for both games to handle
        # the focus change (100s of ms for one stacked under main in the mirrored layout).
        # Not with focus follows mouse: Windows would then move the cursor to the middle of
        # the newly activated window
        Debug "Making $n foreground"
        if {![Foreground $wh]} {
            Debug "Foreground of $n refused, setting focus"
            Focus $wh
        }
    } else {
        # set_focus first: the window gets the keys, the cursor stays where it is
        Focus $wh
        if {$alsoFG} {
            Debug "Also making $n foreground"
            Foreground $wh
        }
    }
    if {$p != 1 && [LayoutMirrored]} {
        # keys go to that window but main stays visible (on top of it)
        LowerUnderMain $wh
    }
    if {$settings(showOverlay)} {
        windowIndicatorN $lastFocusWindow configure -foreground white
        if {[winfo exists .o$p]} {
            .o$p.l configure -foreground $settings(overlayFocusColor)
        }
    }
}

# Focus whichever window is in location/spot 1
proc FocusMain {} {
    global slot2handle
    # either 1 or the window currently swapped to 1
    set n [SlotAtPosition 1]
    if {$n ne "" && [info exists slot2handle($n)]} {
        FocusN $n true
    }
}

proc StayOnTopToggle {} {
    global lastFocusWindow settings slot2handle
    set settings($lastFocusWindow,stayOnTop) [expr {!$settings($lastFocusWindow,stayOnTop)}]
    if {[RealPosition $lastFocusWindow] == $lastFocusWindow} {
        catch {SetStayOnTop $slot2handle($lastFocusWindow) $settings($lastFocusWindow,stayOnTop)}
    } else {
        # windows stacked under main: that's for their mirror
        MirrorsRefreshAll
    }
    Debug "StayOnTopToggle $lastFocusWindow now $settings($lastFocusWindow,stayOnTop)"
}

proc SwapNextWindow {} {
    global swappedWindow maxNumW
    # maxNumW is one more than number of windows
    # we want 2,3,4,...N,1,2,3..N,1... cycle
    if {$maxNumW<3} {
        Debug "Not enough windows to swap"
        return
    }
    set n [expr {$swappedWindow % ($maxNumW-1) + 1}]
    Debug "SwapNextWindow: swappedWindow $swappedWindow maxNumW $maxNumW -> $n"
    SetAsMain $n
}

proc SwapPreviousWindow {} {
    global swappedWindow maxNumW
    # maxNumW is one more than number of windows
    set n [expr {($swappedWindow+$maxNumW-3) % ($maxNumW-1) + 1}]
    Debug "SwapPreviousWindow: swappedWindow $swappedWindow maxNumW $maxNumW -> $n"
    SetAsMain $n
}

proc FocusNextWindow {} {
    global focusWindow maxNumW settings resetTaskId lastFocusWindow
    if {[info exists resetTaskId]} {
        after cancel $resetTaskId
        unset resetTaskId
    }
    if {$maxNumW<3} {
        return
    }
    # maxNumW is one more than number of windows
    set n [expr {$focusWindow % ($maxNumW-1) + 1}]
    Debug "FocusNextWindow: focusWindow $focusWindow maxNumW $maxNumW -> $n"
    if {$settings(rrAlwaysFocus) || $n!=$lastFocusWindow} {
        CheckWindow [list FocusN $n true 0] $n
    }
    # always update even if we were already on the spot (so we move out of it next)
    set focusWindow $n
    if {$settings(autoResetFocusToMain)>0} {
        set resetTaskId [after [expr {round(1000.*$settings(autoResetFocusToMain))}] FocusMain]
    }
}

proc FocusPreviousWindow {} {
    global focusWindow maxNumW
    set n [expr {($focusWindow+$maxNumW-3) % ($maxNumW-1) + 1}]
    Debug "FocusPreviousWindow: focusWindow $focusWindow maxNumW $maxNumW -> $n"
    CheckWindow [list FocusN $n true] $n
}

proc UpdateN {n} {
    global slot2handle slot2position settings
    if {![info exists slot2handle($n)]} {
        Debug "Can't update non existent window $n"
        return
    }
    if {![info exists slot2position($n)]} {
        set slot2position($n) [HomePosition $n]
    }
    # local/temp only
    set wh $slot2handle($n)
    set p $slot2position($n)
    set rp [RealPosition $p]
    # (with fixed spots, window n's area is n+1)
    if {![ValidWindowSettingsN $p] || ![ValidWindowSettingsN $rp]} {
        Debug "Can't update window $n without settings for its area $rp"
        return
    }
    lassign $settings($rp,posXY) lx ly
    lassign $settings($rp,size) lw lh
    set lstayOnTop 0
    # in the mirrored layout, stay on top applies to the mirrors of the windows under main
    if {$rp == $p && [info exists settings($p,stayOnTop)]} {
        set lstayOnTop $settings($p,stayOnTop)
    }
    Debug "Update for $n in pos $p ($rp) : $lx,$ly ${lw}x$lh - $lstayOnTop"
    set raised [Update $wh $lx $ly $lw $lh $lstayOnTop]
    if {$p == 1 && [LayoutMirrored]} {
        RaiseMain
    }
    OverlayLabels
    if {$settings(showOverlay) && [winfo exists .o$p]} {
        if {$raised} {
            Debug "OVERLAY raising $p"
            # hacky/shouldn't be necessary/doesn't seem to work 100%
            after 100 "
                Debug \"changing zorder for $p\"
                raise .o$p
            "
            #twapi::set_window_zorder [list [twapi::tkpath_to_hwnd .o$p]] toplayer
        }
    }
    # swapped or resized
    MirrorsRefreshAll
}

proc windowIndicatorN {n args} {
    global slot2position
    if {![info exists slot2position($n)]} {
        return
    }
    set p $slot2position($n)
    if {![winfo exists .o$p.l]} {
        return
    }
    .o$p.l {*}$args
}

proc SetAsMain {n} {
    global settings lastFocusWindow swappedWindow
    windowIndicatorN $lastFocusWindow configure -foreground white
    SetAsMainInt $n
    MirrorPickSwapped
    set swappedWindow $n
    if {$settings(swapAlsoFocus)} {
        CheckWindow [list FocusN $n true] $n
    } else {
        if {[LayoutMirrored]} {
            # raising main isn't allowed over another game's foreground window: lower the others
            StackUnderMain
        }
        windowIndicatorN $lastFocusWindow configure -foreground $settings(overlayFocusColor)
    }
}

proc SetAsMainInt {n} {
    global slot2handle slot2position settings
    if {![info exists slot2handle($n)]} {
        Debug "SetAsMain $n doesn't exist"
        return
    }
    set p $slot2position($n)
    if {$p==1} {
        Debug "SetAsMain $n already in slot 1"
        return
    }
    if {[FixedSpots]} {
        # n to the main area, the previous main one back to its own area (n's stays empty)
        set m [SlotAtPosition 1]
        Debug "SetAsMain $n (fixed spots) was in $p, main was $m"
        set slot2position($n) 1
        if {$m ne ""} {
            set slot2position($m) [HomePosition $m]
            CheckWindow [list UpdateN $m] $m
        }
        CheckWindow [list UpdateN $n] $n
        return
    }
    if {![info exists slot2position(1)]} {
        Debug "SetAsMain $n no WOB1 to swap with"
        return
    }
    set p1 $slot2position(1)
    Debug "SetAsMain $n called currently was in $p, s1 is in $p1"
    if {$slot2position($p1)!=1} {
        WobError "Bug?" "Unexpected s1 is in $p1 but $p1 is in $slot2position($p1)"
        return
    }
    set slot2position($n) 1
    set slot2position(1) $n
    if {$p1!=1} {
        # Move back whoever was in 1
        set slot2position($p1) $p1
        CheckWindow [list UpdateN $p1] $p1
    }
    # Move 1 to n'th slot
    CheckWindow [list UpdateN 1] 1
    # Move n to 1
    if {$n != 1} {
        CheckWindow [list UpdateN $n] $n
    }
}

proc IsDesktop {w} {
    lassign $w id
    # Probably should have a safer/cleaner way to find toplevel but this works for windows11 24h2 (0x1000c)
    # and earlier versions (0x10010).
    expr {$id==0x10010 || $id==0x1000c}
}

proc TopLevelWindow {w} {
    set n 0
    #Debug "Calling TopLevelWindow $w"
    while 1 {
        set parent [twapi::get_parent_window $w]
        if {$parent == "" || $parent == $w || [IsDesktop $parent]} {
            return $w
        }
        #Debug "Finding Toplevel $w recursing to $parent"
        set w $parent
        incr n
        if {$n>20} {
            error "Unexpected to take over 20 parent to find toplevel for $w, $parent"
        }
    }
    #Debug "Done -> $w (parent $parent)"
    return $w
}


proc Defer {time cmd} {
    after idle [list after $time $cmd]
}

# All our windows (to not capture and to handle pause/overlay hide)
array set ourWindowHandles {}
# value is 3 for game window
# 2 for UI like overlay and wizard and overlay config
# 1 for main UI (no overlay)
# non existant/0 is other windows
# so anything <= 1 should not show overlay,...

proc UpdateHandles {} {
    after idle UpdateOurWindowHandles
}

# first defer is 100ms (2x mouse interval)
set handleRetryCount 2
set handleErrorShown 0

proc UpdateOurWindowHandles {} {
    global ourWindowHandles slot2handle settings handleRetryCount handleErrorShown vers
    array unset ourWindowHandles
    array set topw {}
    foreach w [winfo children .] {
        set topw([winfo toplevel $w]) 1
    }
    array set wid {}
    set notReady 0
    foreach w [array names topw] {
        set wh [twapi::tkpath_to_hwnd $w]
        set tl [TopLevelWindow $wh]
        if {$w in {.ctx .mirrorMenu}} {
            Debug "Ignoring $w $wh $tl"
            continue
        }
        if {$tl==$wh} {
            # not ready
            set notReady 1
            set notReadyCause "$w $wh $tl"
        }
        Debug "$w -> $wh -> $tl"
        set val 2
        if {$w in {. .clip .newProfile .profileRotation .hotkeys .mirrors}} {
            Debug "Found $w to pause"
            set val 1
        }
        set ourWindowHandles($tl) $val
    }
    foreach {n wh} [array get slot2handle] {
        set ourWindowHandles($wh) 3
    }
    Debug "Done refreshing window ids - retry #$handleRetryCount $notReady"
    if {$notReady} {
        if {$handleRetryCount<=92} {
            Defer [expr {$handleRetryCount*$settings(mouseWatchInterval)}] UpdateOurWindowHandles
            incr handleRetryCount 10
            return
        }
        if {$handleErrorShown} {
            Debug "Already shown error $handleRetryCount: $notReadyCause"
        } else {
            set handleErrorShown 1
            WobError "UpdateHandles Error" "Unable to complete updates after $handleRetryCount.\n\nPlease screenshot this and report this bug.\n\nCode: $notReadyCause\n\n$vers"
        }
    }
    set handleRetryCount 2
    # windows captured or gone
    MirrorsRefreshAll
}

# now 4 states: game window and overlay/misc UI is 1 and 2, our main UI 3, neither is 0
proc IsOurs {w} {
    global ourWindowHandles
    if {[IsDesktop $w]} {
        return 0
    }
    set tl [TopLevelWindow $w]
    if {[info exists ourWindowHandles($tl)]} {
        return $ourWindowHandles($tl)
    }
    return 0
}

# TODO: count errors and stop instead of spinning after a while

set autoCaptureErrorCount 0

# Lowest window number of the layout without a captured window (never captured, lost or forgotten), "" if none
proc FirstFreeSlot {} {
    global settings slot2handle
    # (with fixed spots the main area is an extra one: 1 window less)
    for {set n 1} {[HomePosition $n] <= $settings(numWindows)} {incr n} {
        if {![info exists slot2handle($n)]} {
            return $n
        }
    }
    return ""
}

proc AutoCapture {w} {
    global nextWindow settings stayOnTop lastUpdate slot2handle autoCaptureErrorCount
    set n [FirstFreeSlot]
    if {$n eq ""} {
        return
    }
    set nextWindow $n
    set wname "WoW $nextWindow"
    if {[catch {
        if {$settings(borderless)} {
            BorderLess $w 0
        }
        Rename $w $wname
    } err]} {
        set eMsg "Auto capture error: $err for $w - will try later (#$autoCaptureErrorCount)"
        Debug $eMsg
        puts stderr $eMsg
        if {$err=="Access is denied."} {
            incr autoCaptureErrorCount
            # allow some retries before giving up
            if {$autoCaptureErrorCount > 20} {
                WobError "Auto Capture Error" "Access Denied - You should not run $settings(game) as Administrator; it prevents window control from WOB/OMB. Please restart your game windows as non admin. See FAQ."
                set autoCaptureErrorCount 0
            }
        }
        return
    } else {
        set autoCaptureErrorCount 0
    }
    PostCapture $w $wname
}

proc Capture {} {
    global nextWindow settings stayOnTop lastUpdate
    if {$settings(captureForegroundWindow)} {
        set w [twapi::get_foreground_window]
        if {[IsDesktop $w]} {
            Debug "Not capturing desktop window"
            return
        }
        if {[IsOurs $w]} {
            WobError "WOB2027 Error" "Can't capture foreground window: it's (already) ours!"
            return
        }
        set wtitle [twapi::get_window_text $w]
        Debug "Capturing \"$wtitle\""
        if {[lsearch -exact $settings(games) $wtitle]==-1} {
            Debug "New game $wtitle"
            lappend settings(games) $wtitle
            .mbar.game insert [expr {[.mbar.game index end]-1}] checkbutton -label $wtitle -variable settings(game)
            set settings(game) $wtitle
        }
    } else {
        set w [FindGameWindow]
        if {$w eq ""} {
            WobError "WOB2027 Error" "No $settings(game) window found"
            return
        }
    }
    set wname "WoW $nextWindow"
    # We are resizing just after so no need to do it twice,
    # but otherwise it is needed for the inner size of wow to be correct
    if {$settings(borderless)} {
        BorderLess $w 0
    }
    Rename $w $wname
    PostCapture $w $wname
}

proc PostCapture {w wname} {
    global nextWindow stayOnTop lastUpdate settings
    set wasMissing [expr {[FirstFreeSlot] ne ""}]
    # Need to really update if we captured/forgot before
    catch {unset lastUpdate($w)}
    set n $nextWindow
    if {[FixedSpots]} {
        # the main area if there's no main window yet, else its own (known once in the list)
        updateListBox $n $w $wname
        UpdateN $n
    } else {
        if {[RealPosition $n] != $n && [ValidWindowSettingsN 1]} {
            # mirrored layout: under the main window
            Update $w {*}$settings(1,posXY) {*}$settings(1,size) 0
        } else {
            Update $w [GetX] [GetY] [GetWidth] [GetHeight] $stayOnTop
        }
        updateListBox $n $w $wname
        # (back in its own area: its overlay can still show the number of the one that was there)
        OverlayLabels
    }
    if {[LayoutMirrored]} {
        # the new window under main, or the others under it if it's main
        StackUnderMain
        MirrorsRefreshAll
    }
    # that was the last one missing (not for windows added to the layout one by one)
    if {$wasMissing && [FirstFreeSlot] eq ""} {
        # later: PeriodicChecks must see the game window in front first, to notice the change to ours
        Defer 300 ClipboardToFront
    }
}

proc RegisterPerWindowHotkey {n wname} {
    global settings
    if {[info exists settings(hk$n,focus)]} {
        Debug "Setting focus hotkey for $n / $wname: $settings(hk$n,focus)"
        RegisterHotkey "Focus window $n" hk$n,focus [list FocusN $n true]
    } else {
        Debug "No focus hotkey found or set for $n / $wname"
    }
    if {[info exists settings(hk$n,swap)]} {
        Debug "Setting swap hotkey for $n / $wname: $settings(hk$n,swap)"
        RegisterHotkey "Swap window $n" hk$n,swap [list SetAsMain $n]
    } else {
        Debug "No focus hotkey found or set for $n / $wname"
    }
}

proc updateListBox {n w wname} {
    global ourWindowHandles slot2handle slot2position nextWindow maxNumW settings forgottenSlot
    set slot2handle($n) $w
    unset -nocomplain forgottenSlot($w)
    # lost while swapped: the window that is in its position goes back to its own
    set target [HomePosition $n]
    if {[FixedSpots]} {
        # the main area when there's no main window
        set main [SlotAtPosition 1]
        if {$main eq "" || ![info exists slot2handle($main)]} {
            set target 1
        }
    }
    set m [SlotAtPosition $target]
    set slot2position($n) $target
    if {$m ne "" && $m != $n} {
        set slot2position($m) [HomePosition $m]
        CheckWindow [list UpdateN $m] $m
    }
    set ourWindowHandles($w) 3
    RegisterPerWindowHotkey $n $wname
    # 0 based index
    set n0 [expr {$n-1}]
    Debug "n is $n nextWindow is $nextWindow maxNumW is $maxNumW"
    if {$n<$maxNumW} {
        .lbw delete $n0
        .lbw insert $n0 " $wname "
        .lbw see $n0
        .lbw selection set $n0
        # todo: handle update/capture in one place
        .b2 configure -text " Update " -state normal
        return
    }
    # jump by more than 1
    for {set i $maxNumW} {$i < $n} {incr i} {
        .lbw insert end " WoW $i (not present)"
    }
    .lbw insert $n0 " $wname "
    if {[HomePosition $n]>$settings(numWindows) && [HomePosition $n]<10} {
        set settings(numWindows) [HomePosition $n]
        Overlay
    }
    set nextWindow [expr {$n+1}]
    if {$nextWindow>=10} {
        set nextWindow 9
    }
    set maxNumW $nextWindow
}

proc CaptureOrUpdate {} {
    global nextWindow slot2handle settings stayOnTop
    Debug "Capturing/updating $nextWindow"
    # its own area (with fixed spots, window n's is n+1)
    set p [HomePosition $nextWindow]
    set settings($p,posXY) "[GetX] [GetY]"
    set settings($p,size) "[GetWidth] [GetHeight]"
    set settings($p,stayOnTop) $stayOnTop
    if {![info exists slot2handle($nextWindow)]} {
        Capture
    } else {
        UpdateN $nextWindow
    }
    SaveSettings
    CheckAutoKill
}

proc UpdateExcluded {} {
    global skipMonitorText settings
    set v $settings(ignoreMonitorIdx)
    if {$v==0} {
        set txt "None"
    } else {
        set txt "$v"
    }
    set skipMonitorText "Excluding: $txt"
    if {[SetUpMonitors]} {
        ChangeLayout
    }
}

proc UpdateLayoutNumWindows {} {
    global settings layoutNumWindowsText
    set n $settings(numWindows)
    if {[LayoutFixedSpotsDraft] && $n > 0} {
        set layoutNumWindowsText "Layout for [expr {$n-1}] windows + main"
    } else {
        set layoutNumWindowsText "Layout for $n windows"
    }
}

# Fixed spots checked/unchecked: one more/less area for the same windows, relabeled
proc LayoutFixedSpotsChanged {} {
    global settings layoutFixedSpots numWindowsFloat
    if {$layoutFixedSpots && $settings(layoutStacked)} {
        set settings(layoutStacked) 0
    }
    set n [expr {$settings(numWindows) + ($layoutFixedSpots ? 1 : -1)}]
    if {$n >= 0 && $n <= [.layout.s cget -to]} {
        set settings(numWindows) $n
        set numWindowsFloat $n
    }
    UpdateLayoutNumWindows
    ChangeLayout
    LayoutRelabel
}

# Window Layout texts of all the areas (after Fixed spots changed)
proc LayoutRelabel {} {
    set c .layout.c
    if {![winfo exists $c]} {
        return
    }
    foreach item [$c find withtag wowWindow] {
        set tag [lsearch -inline -regexp [$c gettags $item] {^wow\d+$}]
        lassign [SizeOfWindow $tag] x y w h
        UpdateWindowText $tag $w $h
    }
}

proc ChangeNumWindow {v} {
    global settings
    set n [expr round($v)]
    if {$n == $settings(numWindows)} {
        return
    }
    set settings(numWindows) $n
    ChangeLayout
}

proc WindowLayout {} {
    global settings monitorInfo scale skipMonitorText layoutinfo layoutNumWindowsText scaleText snapMenuText numWindowsFloat \
        layoutMirrored layoutFixedSpots
    set tw .layout
    # applied by Save and Apply
    set layoutMirrored $settings(layoutMirrored)
    set layoutFixedSpots $settings(layoutFixedSpots)
    if {[winfo exists $tw]} {
        wm state $tw normal
        raise $tw
        ChangeLayout
        return
    }
    UpdateExcluded
    toplevel $tw
    wm title $tw "WOB2027 Window Layout"
    RememberGeometry $tw layoutGeometry
    LayoutBindClose $tw
    ttk::checkbutton $tw.cbA -variable settings(layoutAuto) -text "Auto" -command ChangeLayout
    tooltip $tw.cbA "Automatically regenerate the layout on any change\nwhen checked. Uncheck for manual layout"
    ttk::checkbutton $tw.cbT -variable settings(layoutTop) -text "Main at bottom" -command ChangeLayout
    tooltip $tw.cbT "Checked if you prefer the main window at the bottom instead of the top of the screen"
    set numWindowsFloat $settings(numWindows)
    ttk::scale $tw.s -variable numWindowsFloat -orien horizontal -from 0 -to 9 -command ChangeNumWindow
    tooltip $tw.s "Select how many windows in your layout."
    ttk::checkbutton $tw.cb1 -variable settings(layoutOneSize) -text "Same size for all" -command ChangeLayout
    ttk::checkbutton $tw.cb2 -variable settings(layoutOneRowCol) -text "One row/col for small windows" -command ChangeLayout
    ttk::checkbutton $tw.cb3 -variable settings(layoutStacked) -text "All Stacked" -command LayoutStackedChanged
    ttk::checkbutton $tw.cb4 -variable layoutMirrored -text "Mirrored" -command LayoutMirroredChanged
    ttk::checkbutton $tw.cb5 -variable settings(layoutTwoBig) -text "2 big" -command ChangeLayout
    tooltip $tw.cb5 "Two big windows side by side (e.g. tank and healer),\nthe others smaller below them.\nOn several monitors: the first 2 windows the same size"
    ttk::checkbutton $tw.cb6 -variable layoutFixedSpots -text "Fixed spots" -command LayoutFixedSpotsChanged
    tooltip $tw.cb6 "Each window keeps its own spot, the main one is an extra area\n(so one more area than windows).\nSwapping sends the previous main window back to its spot,\nthe new main one's spot shows it dimmed in the Mirrored layout"
    tooltip $tw.cb1 "Check or uncheck to redo the layout with\nwindows of the same size (fastest switch later)\nor not (1 big main window and smaller minions windows)"
    tooltip $tw.cb4 "All the game windows stacked under the main one,\nthe other positions show live mirrors of them:\nswaps are instant (no resizing).\nUse the swap hotkeys: clicking a mirror also makes it main,\nbut then the mouse needs to go back to the main window.\nFocus follows mouse only works for the main window:\nuse a regular layout if you play that way."
    tooltip $tw.cb3 "All the windows at the same place, filling the biggest monitor:\nonly the one on top (main) is visible, swap to see another one\n(Mirrored also shows the others)"
    set layoutNumWindowsText "Layout for 9 windows + main"
    set width [expr {2+[string length $layoutNumWindowsText]}]
    UpdateLayoutNumWindows
    grid x $tw.cb6 $tw.cb5 $tw.cb2 - $tw.cb4 -padx 8 -sticky we
    grid $tw.cbA -column 0 -row 0 -sticky {}
    grid [ttk::label $tw.l1 -textvariable layoutNumWindowsText -width $width -anchor c -justify center] $tw.s - $tw.cb1  $tw.cbT $tw.cb3 -sticky we -padx 8
    tooltip $tw.l1 "After automatic layout,\ndrag any window to adjust as necessary,\nuse arrow keys for fine pixel adjustment.\nClick on text to toggle stay on top... etc..."
    frame $tw.asrf
    ttk::radiobutton $tw.asrf.ar0 -value "Any" -text "Any" -variable settings(aspectRatio) -command ChangeLayout
    ttk::radiobutton $tw.asrf.ar1 -value "5/4" -text "5:4" -variable settings(aspectRatio) -command ChangeLayout
    ttk::radiobutton $tw.asrf.ar2 -value "4/3" -text "4:3" -variable settings(aspectRatio) -command ChangeLayout
    ttk::radiobutton $tw.asrf.ar3 -value "16/10" -text "16:10" -variable settings(aspectRatio) -command ChangeLayout
    ttk::radiobutton $tw.asrf.ar4 -value "16/9" -text "16:9" -variable settings(aspectRatio) -command ChangeLayout
    ttk::radiobutton $tw.asrf.ar5 -value "21/9" -text "21:9" -variable settings(aspectRatio) -command ChangeLayout
    ttk::radiobutton $tw.asrf.ar6 -value "Same" -text "Same" -variable settings(aspectRatio) -command ChangeLayout
    tooltip $tw.asrf.ar0 "Biggest windows that fit, whatever their aspect ratio\n(but not taller than wide: 5:4 for portrait spaces)"
    tooltip $tw.asrf.ar6 "Biggest small windows (as with Any),\nthen their aspect ratio for all windows\n(so swapping windows and mouse clicks match)"
    pack [ttk::label $tw.asrf.l2 -text "Aspect ratio:" -anchor w -justify left] $tw.asrf.ar0  $tw.asrf.ar1  $tw.asrf.ar2  $tw.asrf.ar3  $tw.asrf.ar4  $tw.asrf.ar5 $tw.asrf.ar6 -side left -expand 1
    grid $tw.asrf -padx 3 -pady 6 -columnspan 6 -sticky we
    grid [canvas $tw.c -relief ridge -bd 2] -columnspan 6 -padx 5
    grid [ttk::label $tw.linfo -textvariable layoutinfo] -columnspan 6
    ttk::menubutton $tw.monIdx -textvariable skipMonitorText -menu $tw.monIdx.menu
    tooltip $tw.monIdx "Select the monitor(s) to exclude from the automatic layout."
    menu $tw.monIdx.menu -tearoff 0
    set scaleText "Scale: $settings(layoutScale)"
    ttk::menubutton $tw.scaleMenu -textvariable scaleText -menu $tw.scaleMenu.menu
    tooltip $tw.scaleMenu "Pick the scaling down for this visualization (zoom in/out).\nAlso affects the grid."
    menu $tw.scaleMenu.menu -tearoff 0
    foreach scaleLabel {1/16 1/10 1/8 1/6 1/5 1/4 1/3 1/2} {
        $tw.scaleMenu.menu add radiobutton -variable settings(layoutScale) -label $scaleLabel -value $scaleLabel -command UpdateExcluded
    }
    set snapMenuText "Snap to: None"
    ttk::menubutton $tw.snapMenu -textvariable snapMenuText -width [string length $snapMenuText] -menu $tw.snapMenu.menu
    if {$settings(layoutSnap) != 1} {
        set snapMenuText "Snap to: $settings(layoutSnap)"
    }
    tooltip $tw.snapMenu "When releasing manual mouse drag of windows,\nthe top left corner will be rounded to the nearest\nmultiple of this / scale."

    menu $tw.snapMenu.menu -tearoff 0
    foreach snapLabel {None 2 4 5 8 10 16 20 24 32 50 64 100} {
        set v $snapLabel
        if {$snapLabel == "None"} {
            set v 1
        }
        $tw.snapMenu.menu add radiobutton -variable settings(layoutSnap) -label $snapLabel -value $v -command [list set snapMenuText "Snap to: $snapLabel"]
    }
    ttk::style configure WobBoldButton.TButton -font WOBBold
    grid $tw.monIdx $tw.scaleMenu \
        [ttk::checkbutton $tw.ctaskbar -text "Avoid\ntaskbar area" -variable settings(avoidTaskbar) -command UpdateExcluded] \
        [ttk::checkbutton $tw.cstayontop -text "Default to\nStay on top" -variable stayOnTop] \
        $tw.snapMenu \
        [ttk::button $tw.bsave -text " Save and Apply " -command SaveLayout -style WobBoldButton.TButton] -sticky ns -padx 4 -pady 4
    tooltip $tw.bsave "Saves the currently shown layout into permanent settings\nand apply it to any captured WoW windows.\nClose the window without clicking to keep your previous Layout."
    tooltip  $tw.cstayontop "Whether newly laid out window will have\nStay On Top set or not as starting value."
    grid rowconfigure $tw 3 -weight 1
    for {set i 0} {$i<6} {incr i} {
        grid columnconfigure $tw $i -weight 1
    }
    SetUpMonitors
}

proc LayoutStackedChanged {} {
    global settings layoutMirrored layoutFixedSpots
    if {$settings(layoutStacked)} {
        set layoutMirrored 0
        if {$layoutFixedSpots} {
            set layoutFixedSpots 0
            # (also redoes the layout)
            LayoutFixedSpotsChanged
            return
        }
    }
    ChangeLayout
}

proc LayoutMirroredChanged {} {
    global settings layoutMirrored
    if {!$layoutMirrored} {
        return
    }
    if {![MirrorCheckBinary]} {
        set layoutMirrored 0
        return
    }
    if {$settings(layoutStacked)} {
        set settings(layoutStacked) 0
        ChangeLayout
    }
}

proc AddRemoveExcluded {i} {
    global settings
    Debug "updating exclude for $i : $settings(ignoreMonitorIdx)"
    if {$settings(ignoreMonitorIdx) == "0"} {
        set settings(ignoreMonitorIdx) $i
    } elseif {$settings(ignoreMonitorIdx) == "$i"} {
        set settings(ignoreMonitorIdx) 0
    } else {
        set l [split $settings(ignoreMonitorIdx) ,]
        set idx [lsearch -exact $l $i]
        if {$idx == -1} {
            lappend l $i
        } else {
            set l [lreplace $l $idx $idx]
        }
        set settings(ignoreMonitorIdx) [join [lsort -integer $l] ,]
        Debug "updating exclude res $settings(ignoreMonitorIdx)"
    }
    UpdateExcluded
}

# Testing aid, from the -debug console: pretend to have these monitors for the layout window, e.g.
#   FakeMonitors 4k 1440p* 4k:p
# Left to right, each WxH or a name below, * marks the primary (else the first one), :p portrait,
# :t / :b aligned on the top / bottom of the previous one (default centered).
# No argument goes back to the real monitors.
proc FakeMonitors {args} {
    global fakeMonitors
    set sizes {720p {1280 720} 1080p {1920 1080} 1200p {1920 1200} 1440p {2560 1440} 1600p {2560 1600}
        4k {3840 2160} 5k {5120 2880} uw {3440 1440} uw1080 {2560 1080} 5k2k {5120 2160} 32x9 {5120 1440}}
    unset -nocomplain fakeMonitors
    if {[llength $args]} {
        set mons {}
        set primary 0
        set i 0
        foreach spec $args {
            set flags [lassign [split $spec :] size]
            if {[regsub {\*$} $size {} size]} {
                set primary $i
            }
            if {[dict exists $sizes $size]} {
                lassign [dict get $sizes $size] w h
            } elseif {![regexp {^(\d+)x(\d+)$} $size -> w h]} {
                error "Unknown monitor '$size': use WxH or one of [dict keys $sizes]"
            }
            if {"p" in $flags} {
                lassign [list $h $w] w h
            }
            set x 0
            set y 0
            if {$i > 0} {
                lassign [lindex $mons end] px1 py1 x py2
                if {"t" in $flags} {
                    set y $py1
                } elseif {"b" in $flags} {
                    set y [expr {$py2-$h}]
                } else {
                    set y [expr {$py1+($py2-$py1-$h)/2}]
                }
            }
            lappend mons [list $x $y [expr {$x+$w}] [expr {$y+$h}]]
            incr i
        }
        # primary at 0,0 with a taskbar
        lassign [lindex $mons $primary] dx dy
        set fakeMonitors {}
        set i 0
        foreach m $mons {
            lassign $m x1 y1 x2 y2
            set extent [list [expr {$x1-$dx}] [expr {$y1-$dy}] [expr {$x2-$dx}] [expr {$y2-$dy}]]
            set workarea $extent
            if {$i == $primary} {
                lset workarea 3 [expr {[lindex $extent 3]-48}]
            }
            incr i
            lappend fakeMonitors [list -name "\\\\.\\DISPLAY$i" -extent $extent -workarea $workarea -primary [expr {$i-1 == $primary}]]
        }
    }
    if {![winfo exists .layout]} {
        WindowLayout
    }
    UpdateExcluded
}

proc MonitorsInfo {} {
    global fakeMonitors
    if {[info exists fakeMonitors]} {
        return $fakeMonitors
    }
    twapi::get_multiple_display_monitor_info
}

proc SetUpMonitors {} {
    global settings monitorInfo scale skipMonitorText ignoreMonitorIdx scaleText
    set tw .layout
    InitAspectRatio
    if {![winfo exists $tw.c]} {
        return 0
    }
    destroy $tw.c
    grid [canvas $tw.c -relief ridge -bd 2] -row 3 -columnspan 6 -padx 5
    set displayInfo [MonitorsInfo]
    Debug "displayInfo = $displayInfo"
    set n 0
    set i 0
    set colors {navyblue purple darkgreen grey brown black}
    $tw.monIdx.menu delete 0 99
    $tw.monIdx.menu add checkbutton -label "None" -command "set settings(ignoreMonitorIdx) 0; UpdateExcluded" -variable ignoreMonitorIdx(0)
    set ignoreMonitorIdx(0) 1
    set totalArea 0
    set mlist {}
    foreach monitor $displayInfo {
        incr i 1
        $tw.monIdx.menu add checkbutton -label "Display $i"  -command [list AddRemoveExcluded $i] -variable ignoreMonitorIdx($i)
        if {[lsearch -exact [split $settings(ignoreMonitorIdx) ","] $i] != -1} {
            set ignoreMonitorIdx($i) 1
            set ignoreMonitorIdx(0) 0
            Debug "Ignoring monitor $i"
            continue
        }
        set ignoreMonitorIdx($i) 0
        array set info $monitor
        lassign $info(-workarea) x1 y1 x2 y2
        lassign $info(-extent) xx1 yy1 xx2 yy2
        Debug "Workarea $x1,$y1  - $x2,$y2"
        Debug "Extent   $xx1,$yy1  - $xx2,$yy2"
        if {!$settings(avoidTaskbar)} {
            set x1 $xx1
            set y1 $yy1
            set x2 $xx2
            set y2 $yy2
        }
        set monitorInfo($n,x1) $x1
        set monitorInfo($n,y1) $y1
        set monitorInfo($n,x2) $x2
        set monitorInfo($n,y2) $y2
        set width [expr {$x2-$xx1}]
        set height  [expr {$y2-$yy1}]
        set monitorInfo($n,width) $width
        set monitorInfo($n,height) $height
        set area [expr $width*$height]
        set monitorInfo($n,area) $area
        lappend mlist [list $n $area]
        incr totalArea $area
        if {$n==0} {
            set minX $xx1
            set maxX $xx2
            set minY $yy1
            set maxY $yy2
            set minHeight $height
            set minWidth $width
        } else {
            set minX [expr min($minX,$xx1)]
            set maxX [expr max($maxX,$xx2)]
            set minY [expr min($minY,$yy1)]
            set maxY [expr max($maxY,$yy2)]
            set minHeight [expr min($minHeight, $height)]
            set minWidth [expr min($minWidth, $width)]
        }
        $tw.c create rectangle $xx1 $yy1 $xx2 $yy2 -fill [lindex $colors $n] -tag display
        incr n 1
        $tw.c create text $xx2 $yy2 -fill white -text "Display $i " -anchor se -tag display
        Debug "Area $x1,$y1 - $x2,$y2"
    }
    set monitorInfo(n) $n
    # in case all monitors have been skipped
    if {$n == 0} {
        $tw.c create text 0 0 -text "\n   All your monitors are excluded,\n   you need to leave at least 1." -tag wowAll -anchor nw
        return 0
    }
    set monitorInfo(mlist) [lsort -integer -index 1 $mlist]
    set monitorInfo(totalArea) $totalArea
    set monitorInfo(minHeight) $minHeight
    set monitorInfo(minWidth) $minWidth
    parray monitorInfo
    Debug "bbox 1 [$tw.c bbox all]"
    set scale [expr "1.0*$settings(layoutScale)"]
    if {$scale > 0.5} {
        set scale 0.5
    } elseif {$scale < 1./32.} {
        set scale 1./32.
    }
    set scaleText "Scale: $settings(layoutScale)"
    Debug "scale $settings(layoutScale) -> $scale"
    $tw.c scale all 0 0 $scale $scale
    Debug "bbox 2 [$tw.c bbox all]"
    set width [expr $maxX-$minX]
    set height [expr $maxY-$minY]
    $tw.c configure -width [expr {$width*$scale+8}] -height [expr {$height*$scale+8}] \
        -scrollregion [list [expr {$minX*$scale-4}] [expr {$minY*$scale-4}] [expr {$maxX*$scale}] [expr {$maxY*$scale}]]
    Debug "xview [$tw.c xview]"
    Debug "yview [$tw.c xview]"
    Debug "$minX,$minY - $maxX,$maxY - $width x $height"
    LoadLayout
    return $n
}

proc ConstrainWindow {x1 y1 x2 y2 aspectRatio} {
    set w [expr {$x2-$x1}]
    set h [expr {$y2-$y1}]
    if {$aspectRatio == 0} {
        # 'Any' aspect ratio still means not taller than square, if so use 5:4
        if {$w>$h} {
            return [list $x1 $y1 $x2 $y2]
        }
        set aspectRatio [expr {5./4.}]
    }
    set hA [expr {round($w/$aspectRatio)}]
    set wA [expr {round($h*$aspectRatio)}]
    Debug "x1 $x1 x2 $x2 y1 $y1 y2 $y2 : $w x $h -> $w x $hA or $wA x $h ($aspectRatio)"
    if {$h == $hA} {
        return [list $x1 $y1 $x2 $y2]
    }
    if {$h > $hA} {
        if {$y1 < 0} {
            return [list $x1 [expr {$y2-$hA}] $x2 $y2]
        }
        return [list $x1 $y1 $x2 [expr $y1+$hA]]
    }
    # shrink width
    if {$x1 < 0} {
        return [list [expr {$x2-$wA}] $y1 $x2 $y2]
    }
    return [list $x1 $y1 [expr $x1+$wA] $y2]
}

# Game windows in the layout: yellow, more orange when stay on top; muted when dark
proc LayoutWindowColor {pinned} {
    global wobIsDark
    if {[info exists wobIsDark] && $wobIsDark eq "1"} {
        return [lindex {#b8962e #b07d12} $pinned]
    }
    lindex {#ffd633 #ffcc00} $pinned
}

proc LayoutRecolor {} {
    global sot
    set c .layout.c
    if {![winfo exists $c]} {
        return
    }
    foreach id [array names sot] {
        $c itemconfigure wow$id&&wowWindow -fill [LayoutWindowColor $sot($id)]
    }
}

proc SetWindowOnCanvas {id x1 y1 x2 y2} {
    global sot stayOnTop settings
    set c .layout.c
    set tag "wow$id"
    $c delete $tag
    set tags [list $tag "wowAll"]
    set txtTags $tags
    lappend txtTags "wowText"
    lappend tags "wowWindow"
    set w [expr {$x2-$x1}]
    set h [expr {$y2-$y1}]
    $c create rectangle $x1 $y1 $x2 $y2 -fill [LayoutWindowColor 0] -tags $tags
    set pin ""
    set hasPin $stayOnTop
    if {[info exists settings($id,stayOnTop)]} {
        set hasPin $settings($id,stayOnTop)
    }
    if {$hasPin} {
        set pin "📌"
        set sot($id) 1
        after idle "$c raise $tag; $c raise mirrorShape; $c itemconfigure $tag&&wowWindow -fill [LayoutWindowColor 1]"
    } else {
        set sot($id) 0
        after idle "$c itemconfigure $tag&&wowWindow -fill [LayoutWindowColor 0]"
    }
    $c create text $x1 $y1 -text "\n   ${pin}[AreaLabel $id]${pin}\n   $w x $h" -anchor "nw" -tags $txtTags
    Debug "Window $id $x1,$y1 $x2,$y2 ($tags)"
}

# Shows the (manual) mirrors on the layout canvas, above the windows: "M<source window>", MM for main.
# Blue in mirrors edit mode, with their info on mouse over; else grey and ignoring the mouse
# (disabled items) so the windows under them can still be moved. Outline only when hidden
proc LayoutShowMirrors {} {
    global settings scale mirrorEdit
    set c .layout.c
    if {![winfo exists $c]} {
        return
    }
    $c delete mirrorShape
    set state disabled
    set color grey50
    if {$mirrorEdit} {
        set state normal
        set color #1e6fd9
    }
    set fill $color
    if {!$settings(mirrorsShown)} {
        set fill ""
    }
    # not the mirrors of windows past the number of windows (0 is all, as in LoadLayout)
    set n $settings(numWindows)
    set i -1
    foreach m $settings(mirrors) {
        incr i
        lassign [dict get $m geom] x y w h
        set src [dict get $m source]
        if {$src ne "main" && $n > 0 && $src > $n} {
            continue
        }
        set label M$src
        if {$src eq "main"} {
            set label MM
        }
        set tags [list mirrorShape mirrorShape$i]
        $c create rectangle $x $y [expr {$x+$w}] [expr {$y+$h}] -outline $color -fill $fill -width 2 \
            -state $state -tags $tags
        $c create text [expr {$x+$w/2.}] [expr {$y+$h/2.}] -text $label \
            -fill [expr {$fill eq "" ? $color : "white"}] -font TkSmallCaptionFont -state $state -tags $tags
        $c bind mirrorShape$i <Enter> [list LayoutMirrorInfo $i]
    }
    $c scale mirrorShape 0 0 $scale $scale
    $c raise mirrorShape
}

proc LayoutMirrorInfo {i} {
    global settings layoutinfo
    set m [lindex $settings(mirrors) $i]
    set src [dict get $m source]
    set n [MirrorSourceSlot $src]
    set of "WoW $n"
    if {$src eq "main"} {
        set of "main window (now WoW $n)"
    }
    lassign [dict get $m geom] x y w h
    set zoom ""
    if {![catch {MirrorZoomOf $i} z]} {
        set zoom [format ", Zoom %.2fx" $z]
    }
    set layoutinfo "Mirror of $of: Top Left ($x , $y) Size $w x $h$zoom"
}

proc UpdateWindowText {tag w h} {
    global sot
    set c .layout.c
    set t [$c find withtag "$tag&&wowText"]
    regsub {^wow} $tag {} id
    set pin ""
    if {$sot($id)} {
        set pin "📌"
        after idle "$c raise $tag; $c raise mirrorShape; $c itemconfigure $tag&&wowWindow -fill [LayoutWindowColor 1]"
    } else {
        after idle "$c itemconfigure $tag&&wowWindow -fill [LayoutWindowColor 0]"
    }
    $c itemconfigure $t -text "\n   ${pin}[AreaLabel $id]${pin}\n   $w x $h"
}

proc LoadLayout {} {
    global settings scale
    set c .layout.c
    if {![winfo exists $c]} {
        # called from LoadSettings for instance but layout window is not up
        return
    }
    UpdateLayoutNumWindows
    $c delete wowAll
    set n $settings(numWindows)
    if {$n==0 || $n==""} {
        set n 999
    }
    foreach k [array names settings "*,posXY"] {
        set i [lindex [split $k ","] 0]
        lassign $settings($k) x1 y1
        lassign $settings($i,size) w h
        Debug "Found settings for WoW $i $x1 , $y1  $w x $h"
        if {$i>$n} {
            continue
        }
        SetWindowOnCanvas $i $x1 $y1 [expr {$x1+$w}] [expr {$y1+$h}]
    }
    $c scale wowAll 0 0 $scale $scale
    SetupMove
    # after the stay on top windows get raised
    after idle LayoutShowMirrors
    updateIndex
}

proc SizeOfWindow {tag} {
    global scale
    set c .layout.c
    set r [lindex [$c find withtag $tag] 0]
    if {$r == ""} {
        Debug "$tag not found"
        return {}
    }
    lassign [$c coords $r] x1 y1 x2 y2
    set w  [expr {round(($x2-$x1)/$scale)}]
    set h  [expr {round(($y2-$y1)/$scale)}]
    set x1 [expr {round($x1/$scale)}]
    set x2 [expr {round($x2/$scale)}]
    set y1 [expr {round($y1/$scale)}]
    set y2 [expr {round($y2/$scale)}]
    Debug "$tag found [$c coords $r] for saving -> $x1, $y1 - $x2, $y2 -> $w x $h"
    return [list $x1 $y1 $w $h]
}

proc OverlayToggle {} {
    global settings
    set settings(showOverlay) [expr {!$settings(showOverlay)}]
    OverlayUpdate
}

proc OverlayUpdate {} {
    global settings lastFocusWindow slot2position
    set on $settings(showOverlay)
    set lastOverlay $settings(numWindows)
    set plfw $lastFocusWindow
    if {[info exists slot2position($lastFocusWindow)]} {
        set plfw $slot2position($lastFocusWindow)
        Debug "Will show focus on area $plfw for $lastFocusWindow"
    }
    if {$settings(layoutStacked)} {
        set lastOverlay 1
    }
    for {set i 1} {$i<=$lastOverlay} {incr i} {
        set t .o$i
        if {![winfo exists $t]} {
            Debug "Overlay for $i doesn't exist..."
            return
        }
        if {$on} {
            if {$i==$plfw} {
                Debug "Highlight on $i"
                $t.l configure -foreground $settings(overlayFocusColor)
            } else {
                $t.l configure -foreground white
            }
            wm state $t [expr {[OverlayShown $i] ? "normal" : "withdrawn"}]
        } else {
            wm state $t withdrawn
            $t.l configure -foreground white
        }
    }
}

proc OverlayConfig {} {
    global settings
    set tw .overlayConfig
    set settings(showOverlay) 1
    OverlayUpdate
    if {[winfo exists $tw]} {
        wm state $tw normal
        raise $tw
        return
    }
    toplevel $tw
    wm title $tw "WOB2027 Overlay Configuration"
    RememberGeometry $tw overlayConfigGeometry
    grid [ttk::label $tw.l1 -text "Pick the location of the window number overlay:"] -columnspan 3
    grid [ttk::button $tw.b1 -text "\u2b76" -command "OverlayAnchor nw"] [ttk::button $tw.b2 -text "\u2b71" -command "OverlayAnchor n"] [ttk::button $tw.b3 -text "\u2b77" -command "OverlayAnchor ne"]
    grid [ttk::button $tw.b4 -text "\u2b70" -command "OverlayAnchor w"] [ttk::button $tw.b5 -text "\uB7" -command "OverlayAnchor c"] [ttk::button $tw.b6 -text "\u2b72" -command "OverlayAnchor e"]
    grid [ttk::button $tw.b7 -text "\u2b79" -command "OverlayAnchor sw"] [ttk::button $tw.b8 -text "\u2b73" -command "OverlayAnchor s"] [ttk::button $tw.b9 -text "\u2b78" -command "OverlayAnchor se"]
    for {set i 0} {$i<3} {incr i} {
        grid rowconfigure $tw [expr {$i+1}] -weight 1
        grid columnconfigure $tw $i -weight 1
    }
    grid [ttk::label $tw.l2 -text "Overlay transparency:"] -columnspan 3
    grid [ttk::scale $tw.str  -variable settings(overlayAlpha) -command "OverlayTransparency"] -sticky ew -padx 4 -pady 4 -columnspan 3
    grid [button $tw.color -text "Change Focus Color" -bg $settings(overlayFocusColor) -command OverlayChangeFocusColor] -padx 8 -pady 4 -columnspan 3
    grid [ttk::checkbutton $tw.border -text "Overlay border" -variable settings(overlayShowBorder) -command "Overlay; SaveSettings"] -padx 8 -pady 2 -columnspan 3
    grid [ttk::label $tw.lf1 -text "Window 1 font size:"] -columnspan 3
    grid [ttk::scale $tw.sf1 -from 8. -to 128. -variable settings(overlayFontSize1) -command OverlayFontSizes] -sticky ew -padx 4 -pady 4 -columnspan 3
    grid [ttk::label $tw.lf2 -text "Window 2+ font size:"] -columnspan 3
    grid [ttk::scale $tw.sf2 -from 8. -to 128. -variable settings(overlayFontSize2) -command OverlayFontSizes] -sticky ew -padx 4 -pady 4 -columnspan 3

    grid [ttk::checkbutton $tw.clickable -text "Clickable overlay" -variable settings(overlayClickable) -command "Overlay; SaveSettings"] -padx 8 -pady 2 -columnspan 3
    grid [ttk::checkbutton $tw.bigAll -text "Click to swap all area on windows 2+" -variable settings(overlayAllClickable) -command "Overlay; SaveSettings"] -padx 8 -pady 2 -columnspan 3
    tooltip $tw.clickable "Click a window's number to make it the main one\n(window 1's number swaps to the next window)"
    tooltip $tw.bigAll "With Clickable overlay: a click anywhere in windows 2+ swaps\nit to main, but you can't click inside them anymore.\nThe Mirrored layout (Window Layout) does it better:\nclicking a mirror swaps without covering anything."
    grid [ttk::label $tw.lm1 -text "Mouse Focus indicator:" -font WOBBold -anchor w] -columnspan 3 -sticky ew -padx 6
    grid [ttk::label $tw.lm2 -text "Label:" -anchor e] [entry $tw.me1 -width 5 -textvariable settings(mfIndicator,label)] -sticky ew -padx 6
    tooltip $tw.me1 "What is shown when Focus Follow Mouse is on"
    bind $tw.me1 <Return> "AddMouseToRRLabel; SaveSettings"
    grid [ttk::label $tw.lr3 -text "X:" -anchor e] [entry $tw.re2 -width 5 -textvariable settings(rrIndicator,x)] -sticky ew -padx 6
    bind $tw.re2 <Return> OverlayIndicatorPlace
    tooltip $tw.re2 "Relative horizontal position: 0 is left 1 is right, 0.5 is center"
    grid [ttk::label $tw.lr4 -text "Y:" -anchor e] [entry $tw.re3 -width 5 -textvariable settings(rrIndicator,y)] -sticky ew -padx 6
    bind $tw.re3 <Return> OverlayIndicatorPlace
    tooltip $tw.re3 "Relative vertical position: 0 is top 1 is bottom, 0.5 is center"
    grid [ttk::label $tw.lr5 -text "(Hit <Return> to update)" -anchor n] -pady 6 -columnspan 3
    UpdateHandles
}

# Moves the indicators on window 1's overlay to the X/Y of the overlay config, whatever is on
proc OverlayIndicatorPlace {} {
    global settings
    set x $settings(rrIndicator,x)
    set y $settings(rrIndicator,y)
    if {![string is double -strict $x] || ![string is double -strict $y]} {
        Debug "Invalid indicator position $x $y"
        return
    }
    if {[winfo exists .o1.rr]} {
        place configure .o1.rr -relx $x -rely $y
    }
    SaveSettings
}

proc OverlayChangeFocusColor {} {
    global settings lastFocusWindow
    set color [tk_chooseColor -initialcolor gray -title "Choose overlay focus color"]
    if {$color == ""} {
        return
    }
    set settings(overlayFocusColor) $color
    .overlayConfig.color configure -bg $color
    windowIndicatorN $lastFocusWindow configure -foreground $color
    set f .o1.rr
    if {[winfo exist $f]} {
        $f configure -foreground $color
    }
    SaveSettings
}

proc OverlayTransparency {alpha} {
    set i 1
    while {[winfo exists .o$i]} {
        wm attributes .o$i -alpha $alpha
        incr i
    }
}

proc OverlayFontSizes {args} {
    global settings
    set transparentcolor #606060
    set overlayFontSize1 [expr {round($settings(overlayFontSize1))}]
    set overlayFontSize2 [expr {round($settings(overlayFontSize2))}]
    ttk::style configure WobOverlayText.Label -font "Arial $overlayFontSize1 bold" -foreground white -background $transparentcolor
    ttk::style configure WobOverlayTextBig.Label -font "Arial $overlayFontSize2 bold" -foreground white -background $transparentcolor
    ttk::style configure WobOverlayTextBigFull.Label -font "Arial $overlayFontSize2 bold" -foreground white -background black
    return $transparentcolor
}

proc OverlayAnchor {anchor} {
    global settings
    set settings(overlayAnchor) $anchor
    set i 1
    while {[winfo exists .o$i.l]} {
        .o$i.l configure -anchor $anchor
        incr i
    }
    SaveSettings
}

# Wip (aka not working!)
proc SetClickThrough {t} {
    set wh [twapi::tkpath_to_hwnd $t]
    lassign [twapi::get_window_style $wh] style exstyle
    Debug "$t : $wh : [format "%x %x" $style $exstyle]"
    set nex [expr {0x08000000|0x00080000|0x00000008|0x00000020}]
    Debug "$t : $wh : [twapi::get_window_style $wh] -> [format %x $nex]"
    twapi::set_window_style $wh $style $nex
    lassign [twapi::get_window_style $wh] style exstyle
    Debug "$t : $wh : [format "%x %x" $style $exstyle]"
    Debug "$t : $wh : [twapi::get_window_style $wh]"
}

set rrOnLabel ""
# WS_EX_NOACTIVATE | WS_EX_TOOLWINDOW on toplevel t: showing or clicking it doesn't take the activation
proc NoActivate {t} {
    set wh [list [expr {[wm frame $t]}] HWND]
    lassign [twapi::get_window_style $wh] style exstyle
    twapi::set_window_style $wh $style [expr {$exstyle | 0x08000080}]
}

proc Overlay {} {
    global settings rrOnLabel
    set transparentcolor [OverlayFontSizes]
    set lastOverlay $settings(numWindows)
    if {$settings(layoutStacked)} {
        set lastOverlay 1
    }
    set relief flat
    if {$settings(overlayShowBorder)} {
        set relief ridge
    }
    for {set i 1} {$i<=$lastOverlay} {incr i} {
        if {![info exists settings($i,posXY)]} {
            Debug "Numwindows $settings(numWindows) is higher than configured windows... error for $i"
            return
        }
        set t .o$i
        if {![winfo exists $t]} {
            toplevel $t -bd 2 -relief $relief
            # never activated (Tk 9 activates an overrideredirect window when it's shown: the main window then went
            # under the app WOB was started from): style set while still hidden
            wm withdraw $t
            wm overrideredirect $t 1
            wm attributes $t -alpha $settings(overlayAlpha) -topmost 1 -transparentcolor $transparentcolor
            update idletasks
            NoActivate $t
            $t configure -bg $transparentcolor
            ttk::label $t.l -text "$i" -style WobOverlayText.Label -anchor $settings(overlayAnchor)
            if {$i==1} {
                ttk::label $t.rr -text "" -textvariable rrOnLabel -foreground $settings(overlayFocusColor) \
                    -style WobOverlayText.Label -justify center -anchor c
                place $t.rr -in $t -relx $settings(rrIndicator,x) -rely $settings(rrIndicator,y) -anchor c
            }
            pack $t.l -fill both -expand 1
        } else {
            $t configure -relief $relief
        }
        OverlayLabel $i
        if {$i!=1} {
            if {$settings(overlayAllClickable)} {
                $t.l configure -style WobOverlayTextBigFull.Label
            } else {
                $t.l configure -style WobOverlayTextBig.Label
            }
        }
        lassign $settings($i,posXY) x y
        lassign $settings($i,size) w h
        if {[OverlayShown $i]} {
            wm state $t normal
        } else {
            wm state $t withdrawn
        }
        wm geometry $t ${w}x$h+$x+$y
    }
    while {[winfo exists .o$i]} {
        wm state .o$i withdrawn
        incr i
    }
    UpdateHandles
}

# Number (and click action) of the overlay of area i: the window there, else the one it's for (with fixed
# spots, the main one's own area is empty)
proc OverlayLabel {i} {
    global settings
    set t .o$i
    set n [SlotAtPosition $i]
    if {$n eq ""} {
        set n [PositionOwner $i]
    }
    if {$n eq ""} {
        set n 1
    }
    $t.l configure -text $n
    if {$settings(overlayClickable)} {
        if {$i==1} {
            bind $t.l <ButtonPress> SwapNextWindow
            bind $t.rr <ButtonPress> MouseFollowToggle
        } else {
            bind $t.l <ButtonPress> [list SetAsMain $n]
        }
    } else {
        if {$i==1} {
            bind $t.l <ButtonPress> {}
            bind $t.rr <ButtonPress> {}
        } else {
            bind $t.l <ButtonPress> {}
        }
    }
}

# All the overlay numbers from the current positions: updating only the moved windows' areas left old
# numbers where a lost window was involved (swapped while lost, recaptured)
proc OverlayLabels {} {
    set i 1
    while {[winfo exists .o$i.l]} {
        OverlayLabel $i
        incr i
    }
}

proc ResetAll {} {
    global settings lastUpdate lastSOT slot2position slot2handle maxNumW nextWindow
    array unset lastUpdate
    array unset lastSOT
    Debug "Reset all called!"
    set lastGood 0
    set firstBad 0
    for {set i $settings(numWindows)} {$i>=1} {incr i -1} {
        # reset initial position
        set slot2position($i) [HomePosition $i]
        CheckWindow [list UpdateN $i] $i
        if {[info exists slot2handle($i)]} {
            Foreground $slot2handle($i)
            Debug "W $i is ok - last good $lastGood"
            if {$lastGood == 0} {
                set lastGood $i
            }
        } else {
            set firstBad $i
        }
    }
    # with fixed spots the main area is otherwise empty: the first window there
    set main 1
    if {[FixedSpots] && $lastGood} {
        foreach main [lsort -integer [array names slot2handle]] {
            break
        }
    }
    SetAsMain $main
    if {[winfo exist .lbw]} {
        .lbw delete $lastGood end
    }
    set maxNumW [expr {$lastGood+1}]
    if {$firstBad} {
        set nextWindow $firstBad
    } else {
        set nextWindow $maxNumW
    }
    UpdateHandles
    CheckAutoKill
    if {[LayoutMirrored]} {
        # after the windows' Foreground above
        RaiseLayoutMirrors
    }
    Debug "All reset complete: lg $lastGood, fb $firstBad, mx $maxNumW, next $nextWindow"
}

proc SaveLayout {} {
    global settings slot2position scale sot layoutMirrored layoutFixedSpots
    set c .layout.c
    set settings(layoutMirrored) $layoutMirrored
    set settings(layoutFixedSpots) [expr {[info exists layoutFixedSpots] && $layoutFixedSpots && !$settings(layoutStacked)}]
    for {set i 1} {$i<=$settings(numWindows)} {incr i} {
        set coords [SizeOfWindow "wow$i"]
        if {$coords == ""} {
            Debug "$i not found while saving"
            continue
        }
        lassign $coords x1 y1 w h
        set settings($i,posXY) "$x1 $y1"
        set settings($i,size) "$w $h"
        set settings($i,stayOnTop) $sot($i)
        Debug "Sot for $i is $settings($i,stayOnTop) $sot($i)"
    }
    # reset initial positions
    ResetPositions
    if {[LayoutMirrored]} {
        # moving windows under main doesn't change their stacking order
        StackUnderMain
        RaiseMain
    }
    # mirrors of the new layout positions, or none
    MirrorsRefreshAll
    SaveSettings
    Overlay
    updateIndex
}

proc InitAspectRatio {} {
    global settings aspectRatio
    set aspectRatio 0
    catch {set aspectRatio [expr 1.0*$settings(aspectRatio)]}
    Debug "Aspect ratio $settings(aspectRatio) = $aspectRatio"
}

proc ChangeLayout {args} {
    global settings monitorInfo scale aspectRatio sot stayOnTop
    InitAspectRatio
    set layoutOneSize $settings(layoutOneSize)
    set n [expr round($settings(numWindows))]
    set settings(numWindows) $n
    UpdateLayoutNumWindows
    set c .layout.c
    if {![winfo exists $c]} {
        return
    }
    if {!$settings(layoutAuto)} {
        LayoutShowUpToN
        after idle LayoutShowMirrors
        return
    }
    $c delete wowAll
    Debug "*** ChangeLayout $args for $n - onesize $layoutOneSize"
    AutoLayout $n $layoutOneSize
    if {$settings(aspectRatio) == "Same" && $n > 0} {
        # redo the layout with the aspect ratio of the smallest window of the "Any" layout
        set minArea 0
        for {set i 1} {$i<=$n} {incr i} {
            lassign [$c coords "wow$i&&wowWindow"] x1 y1 x2 y2
            set area [expr {($x2-$x1)*($y2-$y1)}]
            if {$minArea == 0 || $area < $minArea} {
                set minArea $area
                set aspectRatio [expr {1.0*($x2-$x1)/($y2-$y1)}]
            }
        }
        Debug "Same aspect ratio for all: $aspectRatio"
        $c delete wowAll
        AutoLayout $n $layoutOneSize
    }
    $c scale wowAll 0 0 $scale $scale
    SetupMove
    after idle LayoutShowMirrors
    updateIndex
}

# Manual layout: only the windows up to the number of windows show, the others are hidden (back when it's
# raised again, from the saved layout if they weren't in this one). 0 is all of them, as in LoadLayout
proc LayoutShowUpToN {} {
    global settings scale
    set c .layout.c
    set n $settings(numWindows)
    foreach item [$c find withtag wowWindow] {
        set tag [lsearch -inline -regexp [$c gettags $item] {^wow\d+$}]
        regsub {^wow} $tag {} id
        $c itemconfigure $tag -state [expr {$n == 0 || $id <= $n ? "normal" : "hidden"}]
    }
    for {set i 1} {$i<=$n} {incr i} {
        if {[$c find withtag wow$i] eq "" && [info exists settings($i,posXY)]} {
            lassign $settings($i,posXY) x1 y1
            lassign $settings($i,size) w h
            SetWindowOnCanvas $i $x1 $y1 [expr {$x1+$w}] [expr {$y1+$h}]
            $c scale wow$i 0 0 $scale $scale
        }
    }
}

proc AutoLayout {n layoutOneSize} {
    global settings monitorInfo aspectRatio
    if {$settings(layoutStacked)} {
        # biggest monitor
        set mIdx [lindex [lindex $monitorInfo(mlist) end] 0]
        set x1 $monitorInfo($mIdx,x1)
        set y1 $monitorInfo($mIdx,y1)
        set x2 $monitorInfo($mIdx,x2)
        set y2 $monitorInfo($mIdx,y2)
        lassign [ConstrainWindow $x1 $y1 $x2 $y2 $aspectRatio] x1 y1 x2 y2
        Debug "Stacked layout on $mIdx $x1 $y1 $x2 $y2"
        for {set i 1} {$i<=$n} {incr i} {
            SetWindowOnCanvas $i $x1 $y1 $x2 $y2
        }
    } elseif {$n<=$monitorInfo(n)} {
        Debug "One Wow per monitor"
        for {set i 0} {$i<$n} {incr i} {
            set x1 $monitorInfo($i,x1)
            set y1 $monitorInfo($i,y1)
            set x2 $monitorInfo($i,x2)
            set y2 $monitorInfo($i,y2)
            if {$layoutOneSize} {
                # prioritize closer to 0,0
                if {$x1<0} {
                    set x1 [expr {$x2-$monitorInfo(minWidth)}]
                } else {
                    set x2 [expr {$x1+$monitorInfo(minWidth)}]
                }
                if {$y1<0} {
                    set y1 [expr {$y2-$monitorInfo(minHeight)}]
                } else {
                    set y2 [expr {$y1+$monitorInfo(minHeight)}]
                }
            }
            lassign [ConstrainWindow $x1 $y1 $x2 $y2 $aspectRatio] x1 y1 x2 y2
            set id [expr {$i+1}]
            SetWindowOnCanvas $id $x1 $y1 $x2 $y2
        }
    } elseif {$monitorInfo(n)==1} {
        # Single monitor
        LayoutOneMonitor 0 1 $n $layoutOneSize 0 0 0 0
    } else {
        # assign windows in proportion of monitor surface
        set mlist $monitorInfo(mlist)
        lassign [lindex $mlist 0] s sArea
        if {!$layoutOneSize && !$settings(layoutTwoBig)} {
            LayoutOneMonitorVariable $s 1 1
            LayoutMonitors [lrange $mlist 1 end] [expr {$monitorInfo(totalArea)-$sArea}] 2 [expr {$n-1}]
        } elseif {!$layoutOneSize && [llength $mlist] == 2} {
            # 2 big: the second one the same size as the main one (smaller if it doesn't fit),
            # the small ones around it
            lassign [lindex $mlist 1] s2
            lassign [CalcSize $s 1] w h
            lassign [LayoutOneMonitorVariable $s2 2 [expr {$n-1}] [list $w $h]] w h
            LayoutOneMonitorOneSize $s 1 1 $w $h 0 0
        } elseif {!$layoutOneSize} {
            # 2 big: alone on the 2 smallest monitors, same size, the small ones on the others
            lassign [lindex $mlist 1] s2 s2Area
            lassign [CalcSize $s 1] w h
            lassign [CalcSize $s2 1] w2 h2
            set w [expr {min($w, $w2)}]
            set h [expr {min($h, $h2)}]
            LayoutOneMonitorOneSize $s 1 1 $w $h 0 0
            LayoutOneMonitorOneSize $s2 2 1 $w $h 0 0
            LayoutMonitors [lrange $mlist 2 end] [expr {$monitorInfo(totalArea)-$sArea-$s2Area}] 3 [expr {$n-2}]
        } else {
            LayoutMonitors $mlist $monitorInfo(totalArea) 1 $n
        }
    }
}

proc LayoutMonitors {mlist totalArea startAt n args} {
    if {[llength $mlist]==0} {
        return $args
    }
    # split windows based on area
    lassign [lindex $mlist 0] s sArea
    set n1 [expr {int(floor(1.0*$n*$sArea/$totalArea))}]
    if {$n1==0} {
        set n1 1
    }
    set n2 [expr {$n-$n1}]
    Debug "Out of $n windows, putting $n1 on $s and rest $n2 on rest (bigger)"

    lassign [CalcSize $s $n1] w1 h1
    if {[llength $args]} {
        lassign $args w2 h2
        set ww [expr {min($w1,$w2)}]
        set wh [expr {min($h1,$h2)}]
    } else {
        set ww $w1
        set wh $h1
    }
    lassign [LayoutMonitors [lrange $mlist 1 end] [expr {$totalArea-$sArea}] [expr {$startAt+$n1}] [expr {$n-$n1}] $ww $wh] ww wh
    LayoutOneMonitorOneSize $s $startAt $n1 $ww $wh 0 0
    return [list $ww $wh]
}

proc LayoutOneMonitor {monitor startAt numWindows sameSize w h maxW maxH} {
    if {$sameSize} {
        LayoutOneMonitorOneSize $monitor $startAt $numWindows $w $h $maxW $maxH
    } else {
        LayoutOneMonitorVariable $monitor $startAt $numWindows
    }
}

proc SplitForN {n} {
    set sq [expr {sqrt($n)}]
    set ysplit [expr {int(floor($sq))}]
    set xsplit [expr {int(ceil($sq))}]
    Debug "I: $n -> $sq ->   $xsplit x $ysplit"
    while 1 {
        set m [expr {$xsplit*$ysplit}]
        if {$m>=$n} {
            Debug "F: $n -> $m ->   $xsplit x $ysplit"
            return [list $xsplit $ysplit]
        }
        incr ysplit 1
    }
}

# Window size for a xdiv x ydiv grid on a w x h monitor and how good it is:
# its area, not counting width past 21:9.
proc GridWindowSize {w h xdiv ydiv} {
    global aspectRatio
    set ww [expr {int($w/$xdiv)}]
    set wh [expr {int($h/$ydiv)}]
    lassign [ConstrainWindow 0 0 $ww $wh $aspectRatio] v1 v2 ww wh
    return [list $ww $wh [expr {min($ww, $wh*21./9.)*$wh}]]
}

proc CalcSize {monitor numWindows} {
    Debug "CalcSize $numWindows on monitor $monitor"
    global monitorInfo
    set w $monitorInfo($monitor,width)
    set h $monitorInfo($monitor,height)
    # most square grid unless another one gives bigger windows (e.g. 1 column on a portrait monitor)
    lassign [SplitForN $numWindows] xdiv ydiv
    lassign [GridWindowSize $w $h $xdiv $ydiv] ww wh score
    for {set x 1} {$x<=$numWindows} {incr x} {
        set y [expr {($numWindows+$x-1)/$x}]
        lassign [GridWindowSize $w $h $x $y] cw ch cscore
        if {$cscore > $score} {
            Debug "Better grid $x x $y: $cw x $ch instead of $xdiv x $ydiv: $ww x $wh"
            lassign [list $x $y $cw $ch $cscore] xdiv ydiv ww wh score
        }
    }
    return [list $ww $wh $xdiv $ydiv]
}

proc LayoutOneMonitorOneSize {monitor startAt numWindows ww wh maxW maxH} {
    Debug "LayoutOneMonitorOneSize $ww x $wh for $numWindows starting at $startAt on monitor $monitor"
    global monitorInfo settings
    set x1 $monitorInfo($monitor,x1)
    set y1 $monitorInfo($monitor,y1)
    set x2 $monitorInfo($monitor,x2)
    set y2 $monitorInfo($monitor,y2)
    lassign [CalcSize $monitor $numWindows] w h xdiv ydiv
    if {$ww == 0} {
        set ww $w
        if {$maxW>0 && $ww>$maxW} {
            set ww $maxW
        }
    }
    if {$wh == 0} {
        set wh $h
        if {$maxH>0 && $wh>$maxH} {
            set wh $maxH
        }
    }
    Debug "Using windows of size $ww x $wh  ($xdiv x $ydiv grid for $numWindows) monitor $monitor: ($x1,$y1) $w x $h"
    for {set x 1} {$x<=$xdiv} {incr x} {
        for {set y 1} {$y<=$ydiv} {incr y} {
            if {$x1<0} {
                set xx [expr {$x2-$x*$ww}]
            } else {
                set xx [expr {$x1+($x-1)*$ww}]
            }
            if {$y1<0 || $settings(layoutTop)} {
                set yy [expr {$y2-$y*$wh}]
            } else {
                set yy [expr {$y1+($y-1)*$wh}]
            }
            SetWindowOnCanvas $startAt $xx $yy [expr {$xx+$ww}] [expr {$yy+$wh}]
            incr startAt 1
            incr numWindows -1
            if {$numWindows == 0} {
                return [list $ww $wh]
            }
        }
    }
    return [list $ww $wh]
}


# Big and small window sizes when a big window is c x c small ones, with 1 big window (inverted L of small
# ones around it) or 2 side by side (small ones below), and the grid of small windows that fits on the monitor.
# maxBig: {w h} the big window can't be bigger than
proc VariableSizes {monitor c nBig {maxBig {}}} {
    global monitorInfo aspectRatio settings
    set mw $monitorInfo($monitor,width)
    set mh $monitorInfo($monitor,height)
    set ar $aspectRatio
    if {$nBig == 2} {
        set bw [expr {$mw/2.}]
        if {$ar == 0 && !$settings(layoutOneRowCol) && 0.75*$mw/$mh > 1} {
            # Any: the shape of 2 big ones over 1 row of small ones (more rows for more windows,
            # instead of squarer big windows). Else the Any 5:4 limit already does that
            set ar [expr {0.75*$mw/$mh}]
        }
    } else {
        set bw [expr {1.0*$mw*$c/($c+1)}]
    }
    set bh [expr {1.0*$mh*$c/($c+1)}]
    # bh/bw will be int after aspect ratio and multiple of small pass
    lassign [ConstrainWindow 0 0 $bw $bh $ar] v1 v2 bw bh
    if {[llength $maxBig]} {
        lassign $maxBig maxW maxH
        set bw [expr {min($bw, $maxW)}]
        set bh [expr {min($bh, $maxH)}]
    }
    # Make sure big size is divisable by sw exactly
    set sw [expr {int($bw/$c)}]
    set sh [expr {int($bh/$c)}]
    set bw [expr {int($sw*$c)}]
    set bh [expr {int($sh*$c)}]
    return [list $bw $bh $sw $sh [expr {$mw/$sw}] [expr {$mh/$sh}]]
}

# maxBig: {w h} the big window can't be bigger than, for the second big window on its own monitor with 2 big:
# then 1 big window even for 2 windows. Returns the big window size
proc LayoutOneMonitorVariable  {monitor startAt numWindows {maxBig {}}} {
    global monitorInfo settings
    # B window being a multiple of same size S window:
    #   BBBBS
    #   BBBBS
    #   BBBBS
    #   BBBBS
    #   SSSSC  ex is 8-9 boxing 1 big 4*2+1 small
    # Small ones making inverted L around big one
    # when small are 1/C size we can make up to  2*C+1 (corner)
    # and more when the aspect ratio leaves columns (or rows) free: smallest C that fits them all.
    # n=3 is special with
    # BB
    # BB
    # SS
    # With 2 big windows: side by side, the small ones in rows below (and in the free columns)
    #   BBBBBB
    #   BBBBBB
    #   SSSSSS
    set fixed [llength $maxBig]
    if {$numWindows<=2 && !$fixed} {
        return [LayoutOneMonitorOneSize $monitor $startAt $numWindows 0 0 0 0]
    }
    set nBig [expr {$settings(layoutTwoBig) && !$fixed ? 2 : 1}]
    set oneRow [expr {$settings(layoutOneRowCol) && !$fixed}]
    if {$oneRow && $nBig == 1} {
        return [LayoutOneRowCol $monitor $startAt $numWindows]
    }
    set k [expr {$numWindows-$nBig}]
    if {$oneRow} {
        # 2 big ones and one row for all the small ones (c can be a half)
        set c [expr {max(1.5, $k/2.)}]
        lassign [VariableSizes $monitor $c $nBig] bw bh sw sh cols rows
    } else {
        for {set c 2} {1} {incr c} {
            lassign [VariableSizes $monitor $c $nBig $maxBig] bw bh sw sh cols rows
            if {$cols*$rows-$nBig*$c*$c >= $k} {
                break
            }
        }
    }
    Debug "Will cut in $c to fit $numWindows: $nBig big $bw x $bh, small $sw x $sh, grid $cols x $rows"
    # small windows, in order: {column below row}, row is the row next to the big ones (below = 0)
    # or the row below them (below = 1)
    set top $settings(layoutTop)
    set cells {}
    if {$nBig == 1} {
        set column {}
        for {set j 0} {$j<$c} {incr j} {
            lappend column [list $c 0 $j]
        }
        set row {}
        for {set i 0} {$i<=$c} {incr i} {
            lappend row [list $i 1 0]
        }
        if {$top} {
            # row (above the big one) first, but filling the column
            set cells [concat [lrange $row 0 [expr {$k-$c-1}]] $column [lrange $row [expr {$k-$c}] end]]
        } else {
            set cells [concat $column $row]
        }
        # columns the aspect ratio left free, top to bottom
        for {set i [expr {$c+1}]} {$i<$cols} {incr i} {
            if {$top} {
                lappend cells [list $i 1 0]
            }
            for {set j 0} {$j<$c} {incr j} {
                lappend cells [list $i 0 $j]
            }
            if {!$top} {
                lappend cells [list $i 1 0]
            }
        }
    } else {
        for {set i 0} {$i<$cols} {incr i} {
            lappend cells [list $i 1 0]
        }
        if {!$oneRow} {
            for {set i [expr {2*$c}]} {$i<$cols} {incr i} {
                for {set j 0} {$j<$c} {incr j} {
                    lappend cells [list $i 0 $j]
                }
            }
        }
    }
    # rows the aspect ratio left free
    if {!$oneRow} {
        for {set j 1} {$j<$rows-$c} {incr j} {
            for {set i 0} {$i<$cols} {incr i} {
                lappend cells [list $i 1 $j]
            }
        }
    }
    set cells [lrange $cells 0 [expr {$k-1}]]
    # main at bottom: the rows below go above, in reverse order
    set rowsAbove 0
    if {$top} {
        set rowsAbove 1
        foreach cell $cells {
            lassign $cell i below j
            if {$below && $j >= $rowsAbove} {
                set rowsAbove [expr {$j+1}]
            }
        }
    }
    set x1 $monitorInfo($monitor,x1)
    set y1 $monitorInfo($monitor,y1)
    set by [expr {$y1+$rowsAbove*$sh}]
    for {set b 0} {$b<$nBig} {incr b} {
        set bx [expr {$x1+$b*$bw}]
        SetWindowOnCanvas $startAt $bx $by [expr {$bx+$bw}] [expr {$by+$bh}]
        incr startAt
    }
    foreach cell $cells {
        lassign $cell i below j
        set xw1 [expr {$x1+$i*$sw}]
        if {!$below} {
            set yw1 [expr {$by+$j*$sh}]
        } elseif {$top} {
            set yw1 [expr {$y1+($rowsAbove-1-$j)*$sh}]
        } else {
            set yw1 [expr {$by+$bh+$j*$sh}]
        }
        SetWindowOnCanvas $startAt $xw1 $yw1 [expr {$xw1+$sw}] [expr {$yw1+$sh}]
        incr startAt
    }
    return [list $bw $bh]
}

# One big window and one row (or column) for all the small ones
#    BBB
#    BBB
#    BBB
#    sss
proc LayoutOneRowCol {monitor startAt numWindows} {
    global monitorInfo aspectRatio settings
    set c [expr {$numWindows-1}]
    set x1 $monitorInfo($monitor,x1)
    set y1 $monitorInfo($monitor,y1)
    set x2 $monitorInfo($monitor,x2)
    set mw $monitorInfo($monitor,width)
    set mh $monitorInfo($monitor,height)
    # if aspect ratio is ok to be wider or equal to screen's
    if {$aspectRatio==0 || $aspectRatio>=1.0*$mw/$mh} {
        # very wide, row below
        set bw $mw
        set bh [expr {1.0*$mh*$c/($c+1)}]
        Debug "Wide ar $aspectRatio vs screen [expr 1.0*$mw/$mh]: using full width,c $c height $bh"
    } else {
        # aspect ratio is set, row to the side
        set bh $mh
        set bw [expr {1.0*$mw*$c/($c+1)}]
        Debug "Not ultra wide: Using full height,c $c width $bw"
    }
    # bh/bw will be int after aspect ratio and multiple of small pass
    Debug "monitor $mw x $mh -> $bw x $bh"
    lassign [ConstrainWindow 0 0 $bw $bh $aspectRatio] v1 v2 bw bh
    # Make sure big size is divisable by sw exactly
    set sw [expr {int($bw/$c)}]
    set sh [expr {int($bh/$c)}]
    set bw [expr {int($sw*$c)}]
    set bh [expr {int($sh*$c)}]
    Debug "Using $bw x $bh for big window"
    set xw1 [expr {$x1+$bw}]
    set yy1 $y1
    if {$settings(layoutTop)} {
        set yy1 [expr {$y1+$sh}]
    }
    SetWindowOnCanvas $startAt $x1 $yy1 $xw1 [expr {$yy1+$bh}]
    incr numWindows -1
    incr startAt 1
    set xw2 [expr {$xw1+$sw}]
    for {set i 0} {$xw2<=$x2 && $i<$c} {incr i 1} {
        set yw1 [expr {$yy1+$i*$sh}]
        set yw2 [expr {$yw1+$sh}]
        SetWindowOnCanvas $startAt $xw1 $yw1 $xw2 $yw2
        incr startAt 1
        incr numWindows -1
    }
    if {$settings(layoutTop)} {
        set yw1 $y1
    } else {
        set yw1 [expr {$y1+$bh}]
    }
    set yw2 [expr {$yw1+$sh}]
    set xw1 $x1
    for {} {$numWindows>0} {incr numWindows -1} {
        set xw2 [expr {$xw1+$sw}]
        SetWindowOnCanvas $startAt $xw1 $yw1 $xw2 $yw2
        set xw1 $xw2
        incr startAt 1
    }
}

proc UpdateLayoutInfo {tag} {
    global layoutinfo sot
    lassign [SizeOfWindow $tag] x1 y1 w h
    regsub {^wow} $tag {} id
    set x ""
    if {$sot($id)} {
        set x ", On top"
    }
    set layoutinfo "[AreaLabel $id]: Top Left ($x1 , $y1) Size $w x $h$x"
}

# Window Layout -> main window: the window clicked, moved or resized in the layout becomes the main window's
# selected one, with its draft size, position and stay on top (updateIndex reads them from the layout)
proc LayoutToMain {tag} {
    global nextWindow
    if {![regexp {^wow(\d+)$} $tag -> id]} {
        return
    }
    if {[LayoutFixedSpotsDraft]} {
        # the main area isn't a window's own
        if {$id == 1} {
            return
        }
        incr id -1
    }
    # also when it's already the selected one: the trace refreshes the fields
    set nextWindow $id
}

# Main window -> Window Layout: the size/position typed in the main window (Enter or leaving the field) moves
# that window in the layout (a preview: Save and Apply in the layout applies it)
proc MainToLayout {} {
    global nextWindow scale settings
    set c .layout.c
    if {![winfo exists $c] || [WindowArea $nextWindow] eq "" || [SizeOfWindow wow[WindowArea $nextWindow]] eq ""} {
        return
    }
    set x [GetX]
    set y [GetY]
    set w [GetWidth]
    set h [GetHeight]
    foreach v [list $x $y $w $h] {
        if {![string is integer -strict $v]} {
            Debug "MainToLayout: not a number in $x $y $w $h"
            return
        }
    }
    if {$w <= 0 || $h <= 0} {
        return
    }
    set tag wow[WindowArea $nextWindow]
    lassign [SizeOfWindow $tag] ox oy ow oh
    if {$ox == $x && $oy == $y && $ow == $w && $oh == $h} {
        return
    }
    Debug "MainToLayout $tag $x $y $w $h"
    # the resize corner is redrawn when the mouse is over the window again
    global lastResize
    $c delete wowResize
    set lastResize ""
    set x1 [expr {$x*$scale}]
    set y1 [expr {$y*$scale}]
    $c coords "$tag&&wowWindow" $x1 $y1 [expr {($x+$w)*$scale}] [expr {($y+$h)*$scale}]
    $c coords "$tag&&wowText" $x1 $y1
    set settings(layoutAuto) 0
    UpdateWindowText $tag $w $h
    UpdateLayoutInfo $tag
}

# Window Layout closed without Save and Apply: the main window shows the saved values again, not the draft
proc LayoutBindClose {tw} {
    # (also called for the widgets inside)
    bind $tw <Destroy> "if {{%W} eq {$tw}} {after idle updateIndex}"
}

# Main window's stay on top checkbox -> that window's pin in the Window Layout
proc MainStayOnTopToLayout {} {
    global nextWindow stayOnTop sot
    set a [WindowArea $nextWindow]
    if {![winfo exists .layout.c] || $a eq "" || [set draft [SizeOfWindow wow$a]] eq ""} {
        return
    }
    set sot($a) $stayOnTop
    lassign $draft x y w h
    UpdateWindowText wow$a $w $h
}

# -- move/resize windows in layout
proc SetupMove {} {
    set c .layout.c
    $c bind wowText <Button-1> {
        set selectedWindow [%W find withtag current]
        set allTags [%W gettags $selectedWindow]
        set selectedTag [lindex $allTags 0]
        regsub {^wow} $selectedTag {} id
        # toggle pin
        set sot($id) [expr {1-$sot($id)}]
        lassign [SizeOfWindow $selectedTag] x1 y1 w h
        UpdateWindowText $selectedTag $w $h
        LayoutToMain $selectedTag
    }
    $c bind wowWindow||wowText||wowResize <ButtonPress-1> {
        set selectedWindow [%W find withtag current]
        set allTags [%W gettags $selectedWindow]
        set selectedTag [lindex $allTags 0]
        lassign [SizeOfWindow $selectedTag] x1 y1 w h
        UpdateLayoutInfo $selectedTag
        LayoutToMain $selectedTag
        set dragMode move
        if {[lsearch -exact $allTags wowResize]!=-1} {
            set dragMode resize
        }
        Debug "Clicked on %W $selectedWindow : $allTags : $selectedTag"
        set atx %x
        set aty %y
    }
    $c bind wowWindow <ButtonRelease-1> {
        set snap $settings(layoutSnap)
        Debug "Released: $snap"
        if {$snap >= 2} {
            lassign [%W coords $selectedRectWindow] x1 y1 x2 y2
            set nx1 [expr {$snap*round(1.0*$x1/$snap)}]
            set ny1 [expr {$snap*round(1.0*$y1/$snap)}]
            Debug "snap to $nx1 $ny1 (from $x1 $y1)"
            %W move $selectedTag [expr {$nx1-$x1}] [expr {$ny1-$y1}]
            UpdateLayoutInfo $selectedTag
        }
        LayoutToMain $selectedTag
    }
    $c bind wowWindow <B1-Motion> {
        set changed_x [expr %x - $atx]
        set changed_y [expr %y - $aty]
        Debug "moving $selectedWindow $changed_x $changed_y"
        %W move $selectedTag $changed_x $changed_y
        set atx %x
        set aty %y
        set settings(layoutAuto) 0
        UpdateLayoutInfo $selectedTag
        LayoutToMain $selectedTag
    }
    $c bind wowResize <B1-Motion> {
        global layoutinfo
        set changed_x [expr %x - $atx]
        set changed_y [expr %y - $aty]
        # resize
        Debug "Resizing $selectedWindow $changed_x $changed_y $aspectRatio"
        set selectedRectWindow [%W find withtag "$selectedTag&&wowWindow"]
        lassign [%W coords $selectedRectWindow] x1 y1 x2 y2
        set w [expr {$x2-$x1}]
        set h [expr {$y2-$y1}]
        set nw [expr {$w+$changed_x}]
        if {$nw < 356*$scale} {
            set nw [expr {356*$scale}]
        }
        set nh [expr {$h+$changed_y}]
        if {$nh < 200*$scale} {
            set nh [expr {200*$scale}]
        }
        lassign [ConstrainWindow 0 0 [expr {$nw/$scale}] [expr {$nh/$scale}] $aspectRatio] v1 v2 w h
        Debug "Resize $selectedTag : $selectedWindow : $selectedRectWindow | $x1 , $y1 ; $w x $h"
        set nx2 [expr {$x1+$w*$scale}]
        set ny2 [expr {$y1+$h*$scale}]
        set atx [expr {$atx+$nx2-$x2}]
        set aty [expr {$aty+$ny2-$y2}]
        %W coords $selectedRectWindow $x1 $y1 $nx2 $ny2
        %W coords $selectedTag&&wowR1 [expr {$nx2-18}] [expr {$ny2-18}] [expr {$nx2-2}] [expr {$ny2-2}]
        %W coords $selectedTag&&wowR2 [expr {$nx2-14}] [expr {$ny2-14}] [expr {$nx2-2}] [expr {$ny2-2}]
        lassign [SizeOfWindow $selectedTag] x1 y1 w h
        set settings(layoutAuto) 0
        UpdateWindowText $selectedTag $w $h
        UpdateLayoutInfo $selectedTag
        LayoutToMain $selectedTag
    }
    global lastResize
    set lastResize ""
    $c bind wowWindow||wowText||wowResize <Enter> {
        set selectedWindow [%W find withtag current]
        set selectedTag [lindex [%W gettags $selectedWindow] 0]
        Debug "Entered %W $selectedWindow $selectedTag - last $lastResize"
        if {$lastResize != $selectedTag} {
            %W delete wowResize
            set lastResize $selectedTag
            set layoutinfo ""
            set selectedRectWindow [%W find withtag "$selectedTag&&wowWindow"]
            lassign [%W coords $selectedTag] x1 y1 x2 y2
            Debug "coords for small resize $x2 $y2"
            set x2 [expr {round($x2)}]
            set y2 [expr {round($y2)}]
            %W create rectangle [expr {$x2-18}] [expr {$y2-18}] [expr {$x2-2}] [expr {$y2-2}] -fill orange -tags [list  $selectedTag "wowAll" "wowResize" "wowR1"]
            %W create rectangle [expr {$x2-14}] [expr {$y2-14}] [expr {$x2-2}] [expr {$y2-2}] -fill darkorange -tags [list  $selectedTag "wowAll" "wowResize" "wowR2"]
            %W raise mirrorShape
        }
        UpdateLayoutInfo $selectedTag
    }
    $c bind display <Enter> {
        set layoutinfo ""
        set selectedTag ""
        if {$lastResize != ""} {
            set lastResize ""
            %W delete wowResize
        }
    }
    bind $c <Enter> {
        Debug "entering canvas %W"
        catch {focus %W}
    }
    bind $c <Leave> {
        set lastResize ""
        set selectedTag ""
        catch {%W delete wowResize}
        set layoutinfo ""
    }
    bind $c <Left> {
        Debug "Left for $selectedTag"
        if {$selectedTag != ""} {
            %W move $selectedTag -$scale 0
            UpdateLayoutInfo $selectedTag
            LayoutToMain $selectedTag
        }
    }
    bind $c <Right> {
        Debug "Right for $selectedTag"
        if {$selectedTag != ""} {
            %W move $selectedTag $scale 0
            UpdateLayoutInfo $selectedTag
            LayoutToMain $selectedTag
        }
    }
    bind $c <Up> {
        Debug "Up for $selectedTag"
        if {$selectedTag != ""} {
            %W move $selectedTag 0 -$scale
            UpdateLayoutInfo $selectedTag
            LayoutToMain $selectedTag
        }
    }
    bind $c <Down> {
        Debug "Down for $selectedTag"
        if {$selectedTag != ""} {
            %W move $selectedTag 0 $scale
            UpdateLayoutInfo $selectedTag
            LayoutToMain $selectedTag
        }
    }
    UpdateHandles
}


# --- Mouse follow focus and raise control

proc GetMouseDelay {} {
    twapi::get_system_parameters_info SPI_GETACTIVEWNDTRKTIMEOUT
}

proc SetMouseDelay {v} {
    twapi::set_system_parameters_info SPI_SETACTIVEWNDTRKTIMEOUT $v
}

proc GetFocusFollowMouse {} {
    twapi::get_system_parameters_info SPI_GETACTIVEWINDOWTRACKING
}

proc SetFocusFollowMouse {v} {
    twapi::set_system_parameters_info SPI_SETACTIVEWINDOWTRACKING $v
}

proc GetMouseRaise {} {
    twapi::get_system_parameters_info SPI_GETACTIVEWNDTRKZORDER
}

proc SetMouseRaise {v} {
    twapi::set_system_parameters_info SPI_SETACTIVEWNDTRKZORDER $v
}

# -- sync with widget values

proc AddMouseToRRLabel {} {
    global settings mouseFollow rrOnLabel
    set left [lindex [split $rrOnLabel \n] 0]
    if {$mouseFollow} {
        set rrOnLabel "$left\n$settings(mfIndicator,label)"
    } else {
        set rrOnLabel "$left"
    }
}

# Windows' focus follows mouse setting from before we first turned it on (mouseOrig: {on delay}) is
# restored when ours is off. Untouched until we turn it on (mouseTouched). Already on with our delay at
# startup means it was kept on at exit by a previous run: then the checkbox shows on and restoring turns it
# off (with Windows' default delay).
proc InitMouseFollow {} {
    global mouseFollow mouseOrig mouseTouched mouseDelay settings
    if {[info exists mouseOrig]} {
        return
    }
    if {[info exists mouseFollow]} {
        # reload from an older version, which always turned it off with the saved mouseDelay
        if {![info exists mouseDelay]} {
            set mouseDelay 500
        }
        set mouseOrig [list 0 $mouseDelay]
        set mouseTouched $mouseFollow
        return
    }
    set on [GetFocusFollowMouse]
    set delay [GetMouseDelay]
    if {$on && $delay == $settings(mouseDelay)} {
        set mouseFollow 1
        set mouseOrig {0 500}
        set mouseTouched 1
    } else {
        set mouseFollow 0
        set mouseOrig [list $on $delay]
        set mouseTouched 0
    }
    Debug "Focus follows mouse at start: $on $delay -> $mouseFollow, restores $mouseOrig"
}

# Checkbox/hotkey changes of mouseFollow: while paused, Windows' setting stays as the user had it until the
# mouse is back in a game window (PeriodicChecks then applies mouseFollow)
proc UpdateMouseFollow {} {
    global mouseFollow isPaused settings
    set paused [expr {[info exists isPaused] && $isPaused && $settings(mouseOutsideWindowsPauses)}]
    ApplyMouseFollow [expr {$mouseFollow && !$paused}]
    AddMouseToRRLabel
}

# Sets Windows' focus follows mouse on with our delay, or back to the user's own setting, unless we never
# turned it on
proc ApplyMouseFollow {on} {
    global settings mouseOrig mouseTouched
    Debug "ApplyMouseFollow $on $settings(mouseDelay) $mouseTouched $mouseOrig"
    if {$on} {
        set mouseTouched 1
        SetMouseDelay $settings(mouseDelay)
        SetFocusFollowMouse 1
        return
    }
    if {!$mouseTouched} {
        return
    }
    lassign $mouseOrig origOn origDelay
    SetMouseDelay $origDelay
    SetFocusFollowMouse $origOn
}

proc UpdateMouseRaise {} {
    global mouseRaise
    SetMouseRaise $mouseRaise
}

#---- Mirrors: live, scaled copies of an area of a game window (DWM thumbnails)

# settings(mirrors) is a list of dicts:
#   source: "main" (whichever window is in position 1) or a window number
#   area: {x y w h} part of the source client area, as fractions of its size
#   geom: {x y w h} of the mirror on screen
#   top: stay on top
#   opacity: optional percentage, see MirrorAlpha
#   focus: optional, see MirrorFocuses
if {![info exists mirrorEdit]} {
    set mirrorEdit 0
}
# Returns 1 if the binary has cffi (needed to call the DWM functions)
proc MirrorInit {} {
    global env mirrorNoSupport
    if {[info commands ::DwmRegisterThumbnail] ne ""} {
        return 1
    }
    if {[info exists mirrorNoSupport]} {
        return 0
    }
    if {[catch {
        package require cffi
        cffi::Wrapper create ::wobDwmapi [file join $env(windir) system32 dwmapi.dll]
        cffi::Wrapper create ::wobUser32 [file join $env(windir) system32 user32.dll]
        cffi::Struct create ::WobRECT {left long top long right long bottom long}
        cffi::Struct create ::WobPOINT {x long y long}
        cffi::Struct create ::WobDWM_THUMBNAIL_PROPERTIES {
            dwFlags ulong rcDestination struct.WobRECT rcSource struct.WobRECT
            opacity uchar fVisible int fSourceClientAreaOnly int
        }
        # HWND/HTHUMBNAIL as 64 bit ints (win64 binary)
        ::wobUser32 stdcall ClientToScreen int {hwnd ulonglong pt {struct.WobPOINT inout}}
        ::wobDwmapi stdcall DwmGetWindowAttribute long {hwnd ulonglong attr ulong value {ulong out} size ulong}
        ::wobDwmapi stdcall DwmUpdateThumbnailProperties long {thumb ulonglong props {struct.WobDWM_THUMBNAIL_PROPERTIES byref}}
        ::wobDwmapi stdcall DwmUnregisterThumbnail long {thumb ulonglong}
        # last as it's the one checked above
        ::wobDwmapi stdcall DwmRegisterThumbnail long {dest ulonglong src ulonglong thumb {ulonglong out}}
    } err]} {
        Debug "No mirror support: $err"
        set mirrorNoSupport 1
        return 0
    }
    return 1
}

# 1 if window wh is on another virtual desktop (Windows cloaks those, DWMWA_CLOAKED)
proc OnOtherDesktop {wh} {
    if {[info commands ::DwmGetWindowAttribute] eq "" && ![MirrorInit]} {
        return 0
    }
    if {[catch {DwmGetWindowAttribute [HwndInt $wh] 14 cloaked 4} hr] || $hr != 0} {
        return 0
    }
    expr {$cloaked != 0}
}

# Our mirrors and overlays are tool windows, which Windows shows on every virtual desktop: they follow the
# desktop of their game window instead (our main window's for overlays without one). desktopAway: the window
# numbers (and "main" for ours) on another desktop
set desktopAway {}
proc DesktopCheck {} {
    global slot2handle desktopAway
    set away {}
    foreach n [lsort -integer [array names slot2handle]] {
        if {[OnOtherDesktop $slot2handle($n)]} {
            lappend away $n
        }
    }
    if {[OnOtherDesktop [list [wm frame .] HWND]]} {
        lappend away main
    }
    if {$away eq $desktopAway} {
        return
    }
    Debug "On another virtual desktop: $away"
    set desktopAway $away
    MirrorsRefreshAll
    OverlayUpdate
}

proc OnOtherDesktopN {n} {
    global desktopAway
    expr {$n in $desktopAway}
}

# Overlay i shown: on and its game window (else our main window) on this desktop
proc OverlayShown {i} {
    global settings slot2handle
    if {!$settings(showOverlay)} {
        return 0
    }
    set n [SlotAtPosition $i]
    if {$n eq "" || ![info exists slot2handle($n)]} {
        set n main
    }
    expr {![OnOtherDesktopN $n]}
}

# Old binaries (before v4.11) can run this script after an update but lack cffi
proc MirrorCheckBinary {} {
    global oldVersion vers
    if {[MirrorInit]} {
        return 1
    }
    set binVers ""
    if {[info exists oldVersion] && $oldVersion ne $vers} {
        set binVers " ($oldVersion)"
    }
    set ans [WobMessage -type yesno -icon warning -title "Outdated binary for Mirrors" \
        -message "Mirrors need the WOB2027 v4.11.0 or newer .exe (your .exe$binVers is older and lacks the needed component, only the script got updated).\n\nDownload and extract the latest WOB2027 zip (Help menu: Get the newest binary release).\n\nOpen the download page now?"]
    if {$ans eq "yes"} {
        Releases
    }
    return 0
}

# Window number currently in layout position p, "" if none
proc SlotAtPosition {p} {
    global slot2position
    foreach {n np} [array get slot2position] {
        if {$np == $p} {
            return $n
        }
    }
    return ""
}

# Fixed spots: each window has its own small area (window n in area n+1), area 1 is the main one's: a swap
# sends the previous main window back to its own area (else the 2 windows exchange their areas)
proc FixedSpots {} {
    global settings
    expr {[info exists settings(layoutFixedSpots)] && $settings(layoutFixedSpots) && !$settings(layoutStacked)}
}

# Area window n goes back to when it's not the main one
proc HomePosition {n} {
    expr {[FixedSpots] ? $n+1 : $n}
}

# Window whose own area is p ("" for the main area with fixed spots)
proc PositionOwner {p} {
    if {![FixedSpots]} {
        return $p
    }
    if {$p == 1} {
        return ""
    }
    expr {$p-1}
}

# Window shown by the mirrored layout's mirror in area p: the one there, with fixed spots always the same one
# (dimmed when it's the main one)
proc LayoutMirrorSource {p} {
    if {[FixedSpots]} {
        return [PositionOwner $p]
    }
    SlotAtPosition $p
}

# Every window in its own area; with fixed spots window 1 (or the first one there) in the main area
proc ResetPositions {} {
    global slot2position slot2handle settings
    for {set n 1} {$n <= $settings(numWindows)} {incr n} {
        set slot2position($n) [HomePosition $n]
    }
    if {[FixedSpots]} {
        foreach n [lsort -integer [array names slot2handle]] {
            set slot2position($n) 1
            break
        }
    }
    for {set n 1} {$n <= $settings(numWindows)} {incr n} {
        CheckWindow [list UpdateN $n] $n
    }
}

# Window Layout (draft, before Save and Apply) labels: with fixed spots, area 1 is "Main" and area n+1 window n's
proc LayoutFixedSpotsDraft {} {
    global layoutFixedSpots settings
    if {![winfo exists .layout] || ![info exists layoutFixedSpots]} {
        return [FixedSpots]
    }
    expr {$layoutFixedSpots && !$settings(layoutStacked)}
}

proc AreaLabel {p} {
    if {![LayoutFixedSpotsDraft]} {
        return "WoW $p"
    }
    if {$p == 1} {
        return "Main"
    }
    return "WoW [expr {$p-1}]"
}

# Main window's selected window number <-> its layout area
proc WindowArea {n} {
    if {![string is integer -strict $n]} {
        return ""
    }
    expr {[LayoutFixedSpotsDraft] ? $n+1 : $n}
}

# Window number for a mirror source
proc MirrorSourceSlot {source} {
    if {$source ne "main"} {
        return $source
    }
    set n [SlotAtPosition 1]
    if {$n eq ""} {
        return 1
    }
    return $n
}

# Mirrored layout: all the game windows stacked at the main position, the other positions
# show mirrors of them (swaps don't resize the windows)
proc LayoutMirrored {} {
    global settings mirroredExiting
    expr {$settings(layoutMirrored) && !$settings(layoutStacked) && ![info exists mirroredExiting] && [MirrorInit]}
}

# On exit the mirrors go away: the windows stacked under main go to their layout positions
# (the mirrored layout setting stays on, they get stacked again at the next start)
proc UnstackWindows {} {
    global slot2handle mirroredExiting
    if {![LayoutMirrored]} {
        return
    }
    set mirroredExiting 1
    foreach n [array names slot2handle] {
        CheckWindow [list UpdateN $n] $n
    }
}

# Layout position whose geometry the window in position p actually has
proc RealPosition {p} {
    if {$p != 1 && [LayoutMirrored]} {
        return 1
    }
    return $p
}

# Client size of window n: the layout size we give it (borderless, as for mouse broadcast scaling),
# rather than its current size which lags as windows are resized asynchronously
proc MirrorSourceSize {n} {
    global settings slot2position slot2handle
    if {[info exists slot2position($n)]} {
        set p [RealPosition $slot2position($n)]
        if {[info exists settings($p,size)]} {
            return $settings($p,size)
        }
    }
    twapi::get_window_client_area_size $slot2handle($n)
}

# {left top right bottom} of the biggest cw x ch aspect ratio area centered in w x h
proc MirrorFit {cw ch w h} {
    if {$w*$ch > $h*$cw} {
        # wider: bars on the sides
        set fw [expr {round(1.0*$h*$cw/$ch)}]
        set l [expr {($w-$fw)/2}]
        return [list $l 0 [expr {$l+$fw}] $h]
    }
    set fh [expr {round(1.0*$w*$ch/$cw)}]
    set t [expr {($h-$fh)/2}]
    list 0 $t $w [expr {$t+$fh}]
}

# {left top right bottom} in client pixels of an area given as fractions
proc MirrorSourceRect {area cw ch} {
    lassign $area fx fy fw fh
    list [expr {round($fx*$cw)}] [expr {round($fy*$ch)}] [expr {round(($fx+$fw)*$cw)}] [expr {round(($fy+$fh)*$ch)}]
}

# Edit mode border of about 2 pixels: crops kx/ky source pixels and the matching bx/by mirror pixels
# on each side so the zoom and the content position don't change. {kx ky bx by}
proc MirrorEditInset {sw sh w h} {
    set kx [expr {int(ceil(2.0*$sw/$w))}]
    set ky [expr {int(ceil(2.0*$sh/$h))}]
    if {2*$kx >= $sw || 2*$ky >= $sh} {
        return {0 0 0 0}
    }
    list $kx $ky [expr {round(1.0*$kx*$w/$sw)}] [expr {round(1.0*$ky*$h/$sh)}]
}

proc HwndInt {wh} {
    expr {[lindex $wh 0]}
}

proc MirrorSet {i key value} {
    global settings
    # not for a deleted mirror (lset would append a broken one)
    if {$i >= [llength $settings(mirrors)]} {
        return
    }
    set m [lindex $settings(mirrors) $i]
    dict set m $key $value
    lset settings(mirrors) $i $m
}

proc MirrorSaveSoon {} {
    global mirrorSaveId
    after cancel $mirrorSaveId
    set mirrorSaveId [after 1000 SaveSettings]
    LayoutShowMirrors
}
set mirrorSaveId ""

proc MirrorDetach {i} {
    global mirrorThumb mirrorSrc mirrorLast
    if {[info exists mirrorThumb($i)]} {
        catch {DwmUnregisterThumbnail $mirrorThumb($i)}
        unset mirrorThumb($i)
    }
    unset -nocomplain mirrorSrc($i) mirrorLast($i)
}

proc MirrorHide {i} {
    MirrorDetach $i
    # not activating when shown again (MirrorRefresh)
    catch {MirrorClickThrough .mirror$i 1}
    wm withdraw .mirror$i
}

# Mirror i opacity percentage (100 if not set)
proc MirrorOpacity {i} {
    global settings
    set m [lindex $settings(mirrors) $i]
    if {[dict exists $m opacity] && [string is integer -strict [dict get $m opacity]]} {
        return [expr {max(10, min(100, [dict get $m opacity]))}]
    }
    return 100
}

# Window alpha for mirror i: never 1.0, Tk then drops WS_EX_LAYERED which click through needs
proc MirrorAlpha {i} {
    expr {min(0.99, [MirrorOpacity $i]/100.)}
}

# Whether mirror i gives the focus to its source window when clicked, or entered with focus
# follows mouse (see MirrorStyle). On by default in WOB: the way to give the keys to that window
proc MirrorFocuses {i} {
    global settings
    set m [lindex $settings(mirrors) $i]
    if {[dict exists $m focus]} {
        return [expr {[dict get $m focus] ? 1 : 0}]
    }
    return 1
}

# Shown mirror under the mouse ("" if none), the last one (created last, on top) if they overlap
proc MirrorUnderMouse {} {
    global settings
    if {!$settings(mirrorsShown) || [catch {twapi::get_mouse_location} coords]} {
        return ""
    }
    lassign $coords x y
    for {set i [expr {[llength $settings(mirrors)]-1}]} {$i >= 0} {incr i -1} {
        set t .mirror$i
        if {[winfo exists $t] && [winfo ismapped $t]} {
            set l [winfo rootx $t]
            set tp [winfo rooty $t]
            if {$x >= $l && $x < $l+[winfo width $t] && $y >= $tp && $y < $tp+[winfo height $t]} {
                return $i
            }
        }
    }
    return ""
}

# Clicks go through the mirror when on; never shows in the taskbar, never takes the focus unless
# activates (it then gives it to its source window, see MirrorActivated)
proc MirrorClickThrough {t on {activates 0}} {
    set wh [list [expr {[wm frame $t]}] HWND]
    lassign [twapi::get_window_style $wh] style exstyle
    # WS_EX_NOACTIVATE | WS_EX_TOOLWINDOW, WS_EX_TRANSPARENT (needs WS_EX_LAYERED, from -alpha)
    set ex [expr {($exstyle | 0x08000080) & ~0x20}]
    if {$on} {
        set ex [expr {$ex | 0x20}]
    }
    if {$activates} {
        set ex [expr {$ex & ~0x08000000}]
    }
    twapi::set_window_style $wh $style $ex
}

# Outside edit mode, a mirror with the focus option catches the mouse and can be activated: Windows
# only lets us give the focus to another window when we got the last input (a hotkey...), not when
# the mouse just enters the mirror, but the mirror being activated (a click, or Windows' focus follows
# mouse, which would otherwise activate the window under it) makes us the foreground window. Others
# let the mouse through
proc MirrorStyle {i} {
    global mirrorEdit
    set t .mirror$i
    $t configure -cursor [expr {$mirrorEdit ? "fleur" : "arrow"}]
    MirrorClickThrough $t [MirrorPassThrough $i] [MirrorActivates $i]
}

proc MirrorPassThrough {i} {
    global mirrorEdit
    expr {!$mirrorEdit && ![MirrorFocuses $i]}
}

proc MirrorActivates {i} {
    global mirrorEdit
    expr {!$mirrorEdit && [MirrorFocuses $i]}
}

# Mirror i got activated: gives the focus to its source window (only with the mouse in it, e.g.
# not when it's shown)
proc MirrorActivated {i} {
    global settings
    if {![MirrorActivates $i] || [MirrorUnderMouse] ne $i} {
        return
    }
    set n [MirrorSourceSlot [dict get [lindex $settings(mirrors) $i] source]]
    Debug "Mirror $i activated, focusing WoW $n"
    CheckWindow [list FocusN $n true] $n
}

# Edit mode mouse actions on mirror i (outside of it, only mirrors with the focus option get them)
proc MirrorEditOnly {args} {
    global mirrorEdit
    if {$mirrorEdit} {
        {*}$args
    }
}

proc MirrorCreate {i} {
    global settings mirrorEdit
    set t .mirror$i
    set m [lindex $settings(mirrors) $i]
    lassign [dict get $m geom] x y w h
    if {![winfo exists $t]} {
        # background shows as a border in edit mode
        toplevel $t -background $settings(overlayFocusColor) -cursor fleur
        # hidden until MirrorClickThrough made it non activating (MirrorRefresh shows it)
        wm withdraw $t
        wm overrideredirect $t 1
        bind $t <ButtonPress-1> [list MirrorEditOnly MirrorDragStart $i %X %Y]
        bind $t <B1-Motion> [list MirrorEditOnly MirrorDrag $i %X %Y]
        bind $t <Motion> [list MirrorEditOnly MirrorCursor $i %x %y]
        bind $t <ButtonRelease-1> [list MirrorEditOnly MirrorDragEnd $i]
        bind $t <MouseWheel> [list MirrorEditOnly MirrorZoom $i %D]
        bind $t <ButtonPress-3> [list MirrorEditOnly MirrorMenu $i %X %Y]
        bind $t <FocusIn> [list MirrorActivated $i]
    }
    wm attributes $t -topmost [dict get $m top] -alpha [MirrorAlpha $i]
    wm geometry $t ${w}x$h+$x+$y
    update idletasks
    # not activating until shown (MirrorRefresh)
    MirrorClickThrough $t [expr {!$mirrorEdit}]
}

# Paused (mouse outside the game windows, e.g. on another app): mirrors are hidden, not in its way.
# Except while editing them (edit mode or the Mirrors window open)
proc MirrorsPaused {} {
    global isPaused settings mirrorEdit
    expr {[info exists isPaused] && $isPaused && $settings(mouseOutsideWindowsPauses)
        && !([info exists mirrorEdit] && $mirrorEdit) && ![winfo exists .mirrors]}
}

# (Re)attach the mirror to its source window and update its areas
proc MirrorRefresh {i} {
    global settings slot2handle mirrorEdit
    set t .mirror$i
    # (an error here, through UpdateN, would make all the windows lost)
    if {![winfo exists $t] || $i >= [llength $settings(mirrors)]} {
        return
    }
    set m [lindex $settings(mirrors) $i]
    set n [MirrorSourceSlot [dict get $m source]]
    if {!$settings(mirrorsShown) || [MirrorsPaused] || ![info exists slot2handle($n)] || [OnOtherDesktopN $n]} {
        MirrorHide $i
        return
    }
    set wh $slot2handle($n)
    if {![twapi::window_exists $wh] || [catch {MirrorSourceSize $n} csize]} {
        Debug "Mirror $i source $n gone"
        MirrorHide $i
        return
    }
    lassign $csize cw ch
    if {[wm state $t] ne "normal"} {
        wm deiconify $t
        update idletasks
        MirrorStyle $i
    }
    lassign [dict get $m geom] x y w h
    lassign [MirrorSourceRect [dict get $m area] $cw $ch] l tp r bt
    lassign {0 0 0 0} kx ky bx by
    if {$mirrorEdit} {
        lassign [MirrorEditInset [expr {$r-$l}] [expr {$bt-$tp}] $w $h] kx ky bx by
    }
    MirrorThumbnail $i $t $n \
        [list [expr {$l+$kx}] [expr {$tp+$ky}] [expr {$r-$kx}] [expr {$bt-$ky}]] \
        [list $bx $by [expr {$w-$bx}] [expr {$h-$by}]]
}

# Shows the src {left top right bottom} client area of window n in the dst area of toplevel t,
# for mirror i (an index in settings(mirrors), or L<position> for the mirrored layout ones)
proc MirrorThumbnail {i t n src dst {opacity 255}} {
    global slot2handle mirrorThumb mirrorSrc mirrorLast
    set hwnd [HwndInt $slot2handle($n)]
    if {![info exists mirrorSrc($i)] || $mirrorSrc($i) != $hwnd} {
        MirrorDetach $i
        set hr [DwmRegisterThumbnail [expr {[wm frame $t]}] $hwnd thumb]
        if {$hr != 0} {
            Debug "Mirror $i DwmRegisterThumbnail error $hr"
            return
        }
        set mirrorThumb($i) $thumb
        set mirrorSrc($i) $hwnd
        Debug "Mirror $i now showing WoW $n"
    }
    # skip if unchanged
    set key [list $src $dst $opacity]
    if {[info exists mirrorLast($i)] && $mirrorLast($i) eq $key} {
        return
    }
    set mirrorLast($i) $key
    lassign $src sl st sr sb
    lassign $dst dl dt dr db
    set props [dict create dwFlags 0x1f \
        rcDestination [dict create left $dl top $dt right $dr bottom $db] \
        rcSource [dict create left $sl top $st right $sr bottom $sb] \
        opacity $opacity fVisible 1 fSourceClientAreaOnly 1]
    DwmUpdateThumbnailProperties $mirrorThumb($i) $props
}

# Mirrors of the windows stacked under the main one, in their layout positions (2 and up)
proc LayoutMirrorsRefresh {} {
    global settings slot2handle slot2position
    set on [LayoutMirrored]
    foreach t [winfo children .] {
        if {[regexp {^\.lmirror(\d+)$} $t -> p] && (!$on || $p > $settings(numWindows))} {
            MirrorDetach L$p
            destroy $t
        }
    }
    if {!$on} {
        return
    }
    set created 0
    set shown 0
    for {set p 2} {$p <= $settings(numWindows)} {incr p} {
        if {![ValidWindowSettingsN $p]} {
            continue
        }
        set t .lmirror$p
        lassign $settings($p,posXY) x y
        lassign $settings($p,size) w h
        set top 0
        if {[info exists settings($p,stayOnTop)]} {
            set top $settings($p,stayOnTop)
        }
        if {![winfo exists $t]} {
            toplevel $t -background black -cursor hand2
            # hidden until made non activating (shown below)
            wm withdraw $t
            wm overrideredirect $t 1
            wm attributes $t -alpha 0.99
            bind $t <ButtonPress-1> [list LayoutMirrorClick $p]
            # the mouse stays on the mirror, now of the previous main: a double click swaps once
            # (clicking again later swaps back)
            bind $t <Double-ButtonPress-1> [list Debug "Double click on mirror $p: swapped once"]
            wm geometry $t ${w}x$h+$x+$y
            update idletasks
            MirrorClickThrough $t 0
            set created 1
        }
        wm attributes $t -topmost $top
        if {[wm geometry $t] ne "${w}x$h+$x+$y"} {
            wm geometry $t ${w}x$h+$x+$y
        }
        set n [LayoutMirrorSource $p]
        if {$n eq "" || ![info exists slot2handle($n)] || ![twapi::window_exists $slot2handle($n)]
                || [OnOtherDesktopN $n] || [catch {MirrorSourceSize $n} csize]} {
            MirrorDetach L$p
            wm withdraw $t
            continue
        }
        if {[wm state $t] ne "normal"} {
            wm deiconify $t
            update idletasks
            MirrorClickThrough $t 0
            set shown 1
        }
        lassign $csize cw ch
        # fixed spots: the main window's own area shows it dimmed (just its opacity changes on a swap)
        set opacity 255
        if {$slot2position($n) == 1} {
            set opacity 90
        }
        MirrorThumbnail L$p $t $n [list 0 0 $cw $ch] [MirrorFit $cw $ch $w $h] $opacity
    }
    if {$shown} {
        RaiseLayoutMirrors
    }
    if {$created} {
        UpdateHandles
    }
}

# Clicking a mirror of the mirrored layout makes that window the main one (unlike OMB, the mouse
# isn't moved to the same place in it: WOB has no cursor control, SetCursorPos is removed at startup)
proc LayoutMirrorClick {p} {
    set n [LayoutMirrorSource $p]
    if {$n ne ""} {
        SetAsMain $n
    }
}

# In the mirrored layout, the main window goes on top of the ones stacked under it
proc RaiseMain {} {
    global slot2handle
    set n [SlotAtPosition 1]
    if {$n eq "" || ![info exists slot2handle($n)]} {
        return
    }
    # HWND_TOP, SWP_NOSIZE|SWP_NOMOVE|SWP_NOACTIVATE|SWP_NOOWNERZORDER|SWP_NOSENDCHANGING|SWP_ASYNCWINDOWPOS
    twapi::SetWindowPos $slot2handle($n) 0 0 0 0 0 0x4613
    RaiseLayoutMirrors
}

# The mirrored layout's mirrors go over other applications' windows too, like main.
# HWND_TOP doesn't move them above other apps' windows when we aren't the foreground app
# (it only reorders ours): HWND_TOPMOST then HWND_NOTOPMOST does (top of the normal windows)
proc RaiseLayoutMirrors {} {
    foreach t [winfo children .] {
        if {![regexp {^\.lmirror\d+$} $t] || [wm state $t] ne "normal"} {
            continue
        }
        set wh [list [expr {[wm frame $t]}] HWND]
        # SWP_NOSIZE|SWP_NOMOVE|SWP_NOACTIVATE|SWP_NOOWNERZORDER|SWP_NOSENDCHANGING
        catch {
            twapi::SetWindowPos $wh {-1 HWND} 0 0 0 0 0x613
            if {![wm attributes $t -topmost]} {
                twapi::SetWindowPos $wh {-2 HWND} 0 0 0 0 0x613
            }
        }
    }
}

# Puts game window wh just under the main one (always allowed, unlike raising main above
# another process' foreground window)
proc LowerUnderMain {wh} {
    global slot2handle
    set n [SlotAtPosition 1]
    if {$n eq "" || ![info exists slot2handle($n)] || $slot2handle($n) eq $wh} {
        return
    }
    twapi::SetWindowPos $wh $slot2handle($n) 0 0 0 0 0x4613
}

proc StackUnderMain {} {
    global slot2handle
    foreach {n wh} [array get slot2handle] {
        LowerUnderMain $wh
    }
}

proc MirrorsRefreshAll {} {
    LayoutMirrorsRefresh
    if {[info commands ::DwmRegisterThumbnail] eq ""} {
        return
    }
    for {set i 0} {[winfo exists .mirror$i]} {incr i} {
        MirrorRefresh $i
    }
}

# Recreate all the mirrors from the settings (startup, profile change, deletion)
proc MirrorsRebuild {} {
    global settings
    for {set i 0} {[winfo exists .mirror$i]} {incr i} {
        MirrorDetach $i
        destroy .mirror$i
    }
    # drop broken mirrors (saved by older versions after a deletion)
    set settings(mirrors) [lmap m $settings(mirrors) {
        if {[catch {dict get $m source; dict get $m area; dict get $m geom; dict get $m top}]} {
            Debug "Ignoring broken mirror $m"
            continue
        }
        set m
    }]
    LayoutShowMirrors
    if {[llength $settings(mirrors)] == 0} {
        return
    }
    if {![MirrorInit]} {
        Debug "Mirrors configured but not supported by this binary"
        return
    }
    for {set i 0} {$i < [llength $settings(mirrors)]} {incr i} {
        MirrorCreate $i
        MirrorRefresh $i
    }
    UpdateHandles
}

proc MirrorsEdit {on} {
    global mirrorEdit
    set mirrorEdit $on
    for {set i 0} {[winfo exists .mirror$i]} {incr i} {
        if {[wm state .mirror$i] eq "normal"} {
            MirrorStyle $i
        }
    }
    MirrorsRefreshAll
    LayoutShowMirrors
    if {!$on} {
        SaveSettings
    }
}

proc MirrorsEditToggle {} {
    global mirrorEdit
    MirrorsEdit [expr {!$mirrorEdit}]
}

proc MirrorsToggle {} {
    global settings
    set settings(mirrorsShown) [expr {!$settings(mirrorsShown)}]
    MirrorsRefreshAll
    LayoutShowMirrors
}

# Sides (some of l r t b) of a w x h mirror near local x,y
proc MirrorEdges {x y w h} {
    set e [expr {min(8, $w/4, $h/4)}]
    set edges ""
    if {$x < $e} {
        append edges l
    } elseif {$x >= $w-$e} {
        append edges r
    }
    if {$y < $e} {
        append edges t
    } elseif {$y >= $h-$e} {
        append edges b
    }
    return $edges
}

proc MirrorCursor {i x y} {
    global mirrorDrag
    if {$mirrorDrag ne ""} {
        return
    }
    set t .mirror$i
    switch [MirrorEdges $x $y [winfo width $t] [winfo height $t]] {
        l - r {set c size_we}
        t - b {set c size_ns}
        lt - rb {set c size_nw_se}
        rt - lb {set c size_ne_sw}
        default {set c fleur}
    }
    $t configure -cursor $c
}

# Moving dx,dy screen pixels the edges of a mirror: same zoom, the source area grows or shrinks
# by whole source pixels (no zoom wobble), within the cw x ch source window. Returns the new {geom area}
proc MirrorEdgeDrag {edges geom area cw ch dx dy} {
    lassign $geom x y w h
    lassign $area fx fy fw fh
    # mirror pixels per source pixel
    set zx [expr {$w/($fw*$cw)}]
    set zy [expr {$h/($fh*$ch)}]
    # in source pixels
    set dx [expr {round($dx/$zx)}]
    set dy [expr {round($dy/$zy)}]
    set minx [expr {int(ceil(16/$zx))}]
    set miny [expr {int(ceil(16/$zy))}]
    set sw [expr {round($fw*$cw)}]
    set sh [expr {round($fh*$ch)}]
    if {[string match *l* $edges]} {
        set dx [expr {max(-round($fx*$cw), min($dx, $sw-$minx))}]
        set fx [expr {$fx+1.0*$dx/$cw}]
        set fw [expr {$fw-1.0*$dx/$cw}]
        set x [expr {$x+$dx*$zx}]
    } elseif {[string match *r* $edges]} {
        set dx [expr {min(round((1-$fx-$fw)*$cw), max($dx, $minx-$sw))}]
        set fw [expr {$fw+1.0*$dx/$cw}]
    }
    if {[string match *t* $edges]} {
        set dy [expr {max(-round($fy*$ch), min($dy, $sh-$miny))}]
        set fy [expr {$fy+1.0*$dy/$ch}]
        set fh [expr {$fh-1.0*$dy/$ch}]
        set y [expr {$y+$dy*$zy}]
    } elseif {[string match *b* $edges]} {
        set dy [expr {min(round((1-$fy-$fh)*$ch), max($dy, $miny-$sh))}]
        set fh [expr {$fh+1.0*$dy/$ch}]
    }
    set w [expr {$fw*$cw*$zx}]
    set h [expr {$fh*$ch*$zy}]
    list [list [expr {round($x)}] [expr {round($y)}] [expr {round($w)}] [expr {round($h)}]] [list $fx $fy $fw $fh]
}

# Source area of mirror i in pixels {w h} (error if the source is gone)
proc MirrorSourcePixels {i} {
    global settings
    set m [lindex $settings(mirrors) $i]
    lassign [MirrorSourceRect [dict get $m area] {*}[MirrorSourceSize [MirrorSourceSlot [dict get $m source]]]] l t r b
    list [expr {$r-$l}] [expr {$b-$t}]
}

# Current zoom of mirror i, relative to the source window at its current size
proc MirrorZoomOf {i} {
    global settings
    lassign [MirrorSourcePixels $i] sw
    lassign [dict get [lindex $settings(mirrors) $i] geom] x y w
    expr {1.0*$w/$sw}
}

# Next (dir>0) or previous round zoom from z, for the edit mode mouse wheel only (mirrors can have any zoom)
proc MirrorNextZoom {z dir} {
    set mirrorZooms [list 0.1 0.2 0.25 [expr {1/3.}] 0.5 [expr {2/3.}] 0.75 1 1.25 1.5 1.75 2 2.5 3 3.5 4 5 6 8]
    if {$dir > 0} {
        foreach s $mirrorZooms {
            if {$s > $z*1.01} {
                return $s
            }
        }
        return [lindex $mirrorZooms end]
    }
    foreach s [lreverse $mirrorZooms] {
        if {$s < $z/1.01} {
            return $s
        }
    }
    return [lindex $mirrorZooms 0]
}

proc MirrorSetZoom {i z} {
    if {[catch {MirrorSourcePixels $i} spx]} {
        return
    }
    lassign $spx sw sh
    MirrorResize $i [expr {max(16, round($sw*$z))}] [expr {max(16, round($sh*$z))}]
}

# Drag from the middle moves the mirror, from a side changes the area
proc MirrorDragStart {i x y} {
    global mirrorDrag settings
    set t .mirror$i
    set m [lindex $settings(mirrors) $i]
    set edges [MirrorEdges [expr {$x-[winfo rootx $t]}] [expr {$y-[winfo rooty $t]}] [winfo width $t] [winfo height $t]]
    set csize {0 0}
    if {$edges ne "" && [catch {MirrorSourceSize [MirrorSourceSlot [dict get $m source]]} csize]} {
        set edges ""
    }
    set mirrorDrag [list $x $y [winfo rootx $t] [winfo rooty $t] $edges [dict get $m geom] [dict get $m area] {*}$csize]
}

proc MirrorDrag {i x y} {
    global mirrorDrag
    if {$mirrorDrag eq ""} {
        return
    }
    lassign $mirrorDrag mx my wx wy edges geom area cw ch
    if {$edges eq ""} {
        wm geometry .mirror$i +[expr {$wx+$x-$mx}]+[expr {$wy+$y-$my}]
        return
    }
    lassign [MirrorEdgeDrag $edges $geom $area $cw $ch [expr {$x-$mx}] [expr {$y-$my}]] ngeom narea
    MirrorSet $i geom $ngeom
    MirrorSet $i area $narea
    lassign $ngeom nx ny nw nh
    wm geometry .mirror$i ${nw}x$nh+$nx+$ny
    MirrorRefresh $i
}

proc MirrorDragEnd {i} {
    global settings mirrorDrag
    if {$mirrorDrag eq ""} {
        return
    }
    if {[lindex $mirrorDrag 4] eq ""} {
        lassign [dict get [lindex $settings(mirrors) $i] geom] x y w h
        MirrorSet $i geom [list [winfo rootx .mirror$i] [winfo rooty .mirror$i] $w $h]
    }
    set mirrorDrag ""
    MirrorSaveSoon
}
set mirrorDrag ""

proc MirrorResize {i w h} {
    global settings
    lassign [dict get [lindex $settings(mirrors) $i] geom] x y
    MirrorSet $i geom [list $x $y $w $h]
    wm geometry .mirror$i ${w}x$h
    MirrorRefresh $i
    MirrorSaveSoon
}

# Mouse wheel zoom, to the next/previous round zoom
proc MirrorZoom {i delta} {
    if {[catch {MirrorZoomOf $i} z]} {
        return
    }
    MirrorSetZoom $i [MirrorNextZoom $z $delta]
}

proc MirrorMenu {i x y} {
    global settings mirrorMenuSource mirrorMenuTop mirrorMenuOpacity mirrorMenuFocus
    set mn .mirrorMenu
    destroy $mn
    menu $mn -tearoff 0
    set m [lindex $settings(mirrors) $i]
    set mirrorMenuSource [dict get $m source]
    set mirrorMenuTop [dict get $m top]
    $mn add command -label "Select area again..." -command [list MirrorSelect $i]
    set label Zoom
    if {![catch {MirrorZoomOf $i} z]} {
        # relative to the source as it currently is (smaller when in a small layout position)
        set label [format "Zoom (now %.2fx of WoW %s)" $z [MirrorSourceSlot $mirrorMenuSource]]
    }
    menu $mn.zoom -tearoff 0
    foreach z {0.5 1 1.5 2 3 4} {
        $mn.zoom add command -label "${z}x" -command [list MirrorSetZoom $i $z]
    }
    $mn add cascade -label $label -menu $mn.zoom
    set mirrorMenuOpacity [MirrorOpacity $i]
    menu $mn.opacity -tearoff 0
    foreach o {100 90 80 70 60 50 40 30} {
        $mn.opacity add radiobutton -label "$o%" -value $o -variable mirrorMenuOpacity -command [list MirrorChangeOpacity $i]
    }
    $mn add cascade -label "Opacity (now $mirrorMenuOpacity%)" -menu $mn.opacity
    $mn add checkbutton -label "Stay on top" -variable mirrorMenuTop -command [list MirrorChangeTop $i]
    $mn add separator
    set mirrorMenuFocus [MirrorFocuses $i]
    $mn add checkbutton -label "Click or focus follows mouse focuses the source window" -variable mirrorMenuFocus -command [list MirrorChangeFocus $i]
    $mn add radiobutton -label "Source: main window" -value main -variable mirrorMenuSource -command [list MirrorChangeSource $i]
    # (with fixed spots the main area is an extra one: 1 window less)
    for {set n 1} {[HomePosition $n] <= $settings(numWindows)} {incr n} {
        $mn add radiobutton -label "Source: WoW $n" -value $n -variable mirrorMenuSource -command [list MirrorChangeSource $i]
    }
    $mn add separator
    $mn add command -label "Delete" -command [list MirrorDelete $i]
    $mn add command -label "Done editing" -command {MirrorsEdit 0}
    WobPopup $mn $x $y
}

proc MirrorChangeSource {i} {
    global mirrorMenuSource
    MirrorSet $i source $mirrorMenuSource
    MirrorRefresh $i
    MirrorSaveSoon
}

proc MirrorChangeTop {i} {
    global mirrorMenuTop
    MirrorSet $i top $mirrorMenuTop
    wm attributes .mirror$i -topmost $mirrorMenuTop
    MirrorSaveSoon
}

proc MirrorChangeFocus {i} {
    global mirrorMenuFocus
    MirrorSet $i focus $mirrorMenuFocus
    MirrorSaveSoon
}

proc MirrorChangeOpacity {i} {
    global mirrorMenuOpacity
    MirrorSet $i opacity $mirrorMenuOpacity
    wm attributes .mirror$i -alpha [MirrorAlpha $i]
    MirrorSaveSoon
}

proc MirrorDelete {i} {
    global settings mirrorDrag
    # a pending "Select area again" or drag would change the next mirror or a deleted one
    destroy .mirrorSel
    set mirrorDrag ""
    set settings(mirrors) [lreplace $settings(mirrors) $i $i]
    MirrorsRebuild
    SaveSettings
}

# Semi transparent toplevel t over the client area of game window n, with a centered text.
# Returns the client area {x y w h} on screen
proc MirrorOverlay {t n cursor text} {
    global slot2handle
    set wh $slot2handle($n)
    set pt [dict create x 0 y 0]
    ClientToScreen [HwndInt $wh] pt
    lassign [twapi::get_window_client_area_size $wh] cw ch
    set x [dict get $pt x]
    set y [dict get $pt y]
    destroy $t
    toplevel $t -cursor $cursor
    wm overrideredirect $t 1
    wm attributes $t -topmost 1 -alpha 0.4
    wm geometry $t ${cw}x$ch+$x+$y
    canvas $t.c -background gray20 -highlightthickness 0
    pack $t.c -fill both -expand 1
    $t.c create text [expr {$cw/2}] [expr {$ch/2}] -fill white -font WOBBold -justify center -text $text -tags label
    list $x $y $cw $ch
}

proc MirrorPickClose {} {
    foreach t [winfo children .] {
        if {[string match .mirrorPick* $t]} {
            destroy $t
        }
    }
}

# Windows all at the main position (only the one on top can be picked)
proc MirrorPickStacked {} {
    global settings
    expr {$settings(layoutStacked) || [LayoutMirrored]}
}

proc MirrorPickText {n} {
    set s "WoW $n\nClick to mirror an area of this window"
    if {[MirrorPickStacked]} {
        append s "\n(swap first to mirror another one)"
    }
    append s "\n(Escape to cancel)"
}

# Step 1 of adding a mirror: an overlay on each game window, click one to then select its area
proc MirrorPick {} {
    global slot2handle
    if {![MirrorCheckBinary]} {
        return
    }
    MirrorPickClose
    set t ""
    foreach n [array names slot2handle] {
        if {![MirrorPickStacked]} {
            set t .mirrorPick$n
        } elseif {$n eq [SlotAtPosition 1]} {
            set t .mirrorPickMain
        } else {
            continue
        }
        if {[catch {MirrorOverlay $t $n hand2 [MirrorPickText $n]} err]} {
            Debug "Mirror pick WoW $n: $err"
            destroy $t
            continue
        }
        bind $t.c <ButtonRelease-1> "MirrorPickClose; MirrorSelect {} $n"
        bind $t <Escape> MirrorPickClose
    }
    update
    if {[winfo exists $t]} {
        focus -force $t.c
    } else {
        WobError "No window to mirror" "No WoW window could be found, there is nothing to mirror"
    }
}

# Stacked windows: the pick overlay is for the window now on top
proc MirrorPickSwapped {} {
    set t .mirrorPickMain
    set n [SlotAtPosition 1]
    if {![winfo exists $t] || $n eq ""} {
        return
    }
    $t.c itemconfigure label -text [MirrorPickText $n]
    bind $t.c <ButtonRelease-1> "MirrorPickClose; MirrorSelect {} $n"
    raise $t
}

# Transparent overlay on the source window to drag the area to mirror. i is the mirror to change,
# empty to add a new one of window n
proc MirrorSelect {i {n ""}} {
    global settings slot2handle mirrorSelect
    if {![MirrorCheckBinary]} {
        return
    }
    if {$i eq ""} {
        # new mirrors stay on the window they were taken from (right click to follow main instead)
        set source $n
    } else {
        set source [dict get [lindex $settings(mirrors) $i] source]
        set n [MirrorSourceSlot $source]
    }
    if {![info exists slot2handle($n)]} {
        WobError "No window to mirror" "WoW $n isn't captured, there is nothing to mirror"
        return
    }
    set t .mirrorSel
    if {[catch {MirrorOverlay $t $n crosshair "Drag a rectangle around the area of WoW $n to mirror\n(Escape to cancel)"} rect]} {
        destroy $t
        WobError "No window to mirror" "WoW $n can't be found: $rect"
        return
    }
    set mirrorSelect [list $i $source {*}$rect]
    bind $t.c <ButtonPress-1> {
        set mirrorSelStart [list %x %y]
        .mirrorSel.c delete sel
        .mirrorSel.c create rectangle %x %y %x %y -outline red -width 2 -tags sel
    }
    bind $t.c <B1-Motion> {.mirrorSel.c coords sel {*}$mirrorSelStart %x %y}
    bind $t.c <ButtonRelease-1> {MirrorSelectDone {*}$mirrorSelStart %x %y}
    bind $t <Escape> {destroy .mirrorSel}
    update
    focus -force $t.c
}

proc MirrorSelectDone {x1 y1 x2 y2} {
    global settings mirrorSelect
    set w [expr {abs($x2-$x1)}]
    set h [expr {abs($y2-$y1)}]
    if {$w < 4 || $h < 4} {
        return
    }
    destroy .mirrorSel
    lassign $mirrorSelect i source sx sy cw ch
    set l [expr {min($x1,$x2)}]
    set t [expr {min($y1,$y2)}]
    set area [list [expr {1.0*$l/$cw}] [expr {1.0*$t/$ch}] [expr {1.0*$w/$cw}] [expr {1.0*$h/$ch}]]
    Debug "Mirror $i of $source area $area"
    if {$i eq ""} {
        # 1:1, shifted from the source area so it's visible, to be moved in edit mode
        lappend settings(mirrors) [dict create source $source area $area \
            geom [list [expr {$sx+$l+30}] [expr {$sy+$t+30}] $w $h] top 1]
        set settings(mirrorsShown) 1
        MirrorsRebuild
        MirrorsEdit 1
    } else {
        # keep the width, new aspect ratio
        MirrorSet $i area $area
        lassign [dict get [lindex $settings(mirrors) $i] geom] x y mw
        MirrorResize $i $mw [expr {max(16, round(1.0*$mw*$h/$w))}]
    }
    SaveSettings
}

proc MirrorsDialog {} {
    global settings mirrorEdit
    if {![MirrorCheckBinary]} {
        return
    }
    set tw .mirrors
    if {![winfo exists $tw]} {
        toplevel $tw
        wm title $tw "WOB Mirrors"
        wm resizable $tw 0 0
        RememberGeometry $tw mirrorsGeometry
        wm protocol $tw WM_DELETE_WINDOW MirrorsDialogClose
        set help "Mirrors are live copies of an area of a game window, e.g. the minimap.\n"
        append help "They show the window they were taken from, wherever it is\n"
        append help "(or whichever window is main: right click, Source: main window).\n"
        append help "They hide while the mouse is outside the game windows (paused).\n"
        append help "While this window is open (edit mode), drag mirrors to move them,\n"
        append help "drag their sides to extend or shrink the mirrored area,\n"
        append help "use the mouse wheel to zoom and right click for options.\n"
        append help "Otherwise clicking a mirror, or just moving the mouse into it with\n"
        append help "focus follows mouse, focuses its source window (right click option;\n"
        append help "when off, the mirror lets mouse clicks through)."
        grid [ttk::label $tw.l -justify left -text $help] -padx 8 -pady 6 -sticky w
        grid [ttk::button $tw.add -text "Add a mirror: click a window, then drag the area to mirror..." -command MirrorPick] -padx 8 -pady 4 -sticky we
        grid [ttk::checkbutton $tw.edit -text "Edit mode" -variable mirrorEdit -command {MirrorsEdit $mirrorEdit}] -padx 8 -sticky w
        grid [ttk::checkbutton $tw.shown -text "Show mirrors" -variable settings(mirrorsShown) -command "MirrorsRefreshAll; LayoutShowMirrors; SaveSettings"] -padx 8 -sticky w
        grid [ttk::button $tw.close -text Close -command MirrorsDialogClose] -padx 8 -pady 6
        UpdateHandles
    }
    wm state $tw normal
    raise $tw
    MirrorsEdit 1
}

proc MirrorsDialogClose {} {
    destroy .mirrors
    MirrorsEdit 0
}

#---- settings and initial setup

# default hotkeys (change/add more in you wowopenboxSettings.tcl)
for {set i 1} {$i<=12} {incr i} {
    set settings(hk$i,focus) "Ctrl-F$i"
    set settings(hk$i,swap) "Ctrl-Shift-F$i"
}

array set settings {
    appearance auto
    hk,capture "Ctrl-Shift-C"
    hk,mouseTrack "Ctrl-Shift-M"
    hk,focusNextWindow "Ctrl-Shift-N"
    hk,focusPreviousWindow "Ctrl-Shift-P"
    hk,swapPreviousWindow "Ctrl-Shift-0xC0"
    hk,swapNextWindow "Ctrl-0xC0"
    hk,focusFollowMouse "Ctrl-Shift-F"
    hk,stayOnTopToggle "Ctrl-Shift-T"
    hk,overlayToggle "Ctrl-Shift-O"
    DEBUG 0
    focusAlsoFG 1
    swapAlsoFocus 1
    numWindows 0
    aspectRatio "Same"
    ignoreMonitorIdx 0
    avoidTaskbar 1
    layoutOneSize 0
    layoutOneRowCol 0
    layoutTwoBig 0
    layoutFixedSpots 0
    layoutStacked 0
    layoutMirrored 0
    layoutScale "1/6"
    layoutSnap 4
    layoutMaxWindows 32
    layoutAuto 1
    layoutTop 0
    showOverlay 1
    overlayFocusColor "#0080ff"
    overlayAlpha 0.7
    overlayAnchor n
    overlayShowBorder 0
    overlayClickable 1
    overlayAllClickable 0
    overlayFontSize1 48
    overlayFontSize2 48
    game "World of Warcraft"
    games {"World of Warcraft" "Overwatch" "EVE" "Star Wars\u2122: The Old Republic\u2122"}
    captureForegroundWindow 0
    lastUpdateChecked 0
    profile "Default"
    profiles {"Default"}
    profilesNotRotated {"Default"}
    hk,nextProfile "Ctrl-Shift-L"
    hk,previousProfile "Ctrl-Shift-Alt-L"
    borderless 1
    rrAlwaysFocus 1
    autoResetFocusToMain 1
    hk,focusMain "Ctrl-Shift-W"
    hk,resetAll "Ctrl-Shift-Alt-R"
    rrIndicator,x 0.5
    rrIndicator,y 0.7
    mfIndicator,label 🐭
    autoKillName "WowVoiceProxy.exe"
    autoKillOn 1
    mouseDelay 0
    mouseFocusOffAtExit 1
    mouseFocusOnAtStart 0
    mouseWatchInterval 50
    mouseOutsideWindowsPauses 1
    autoCapture 1
    clipboardAtStart 0
    dontCaptureList {explorer.exe SndVol.exe}
    mirrors {}
    mirrorsShown 1
    hk,mirrorsToggle ""
    hk,mirrorsEdit ""
}
set settings(mouseInsideGameWindowFocuses) 0
array set hotkeyDefaults [array get settings hk*,*]


# globals
# default appearance (follows Windows) already for the duplicate error
ApplyAppearance
AppearanceBindings
FindOtherCopy
if {![info exists pos]} {
    # position of the next move window
    set pos "0 0"
    # size to set
    set windowSize "1920 1080"
    # stay on top
    set stayOnTop 0
    # "next" window/slot #, start from slot 1
    set nextWindow 1
    # max ever set in list box
    set maxNumW 1
    # currently focused windows for normal rotation
    set focusWindow 1
    # Actual last focused window (at least as far as WOB is concerned)
    set lastFocusWindow 1
    # last swapped window
    set swappedWindow 1
    # hotkey ok
    set hotkeyOk 1
}

if {![info exists lastFocusWindow]} {
    set lastFocusWindow $focusWindow
}

LoadSettings
if {[info exists initProfile]} {
    Debug "Loading cmd line initProfile $initProfile"
    set settings(profile) $initProfile
    unset initProfile
    LoadProfile
}
ApplyAppearance
AppearanceBindings
# after the appearance, for its possible error message
if {$inStore && ![info exists storeFilesCopied]} {
    set storeFilesCopied 1
    StoreCopyFiles $storeExeDir $app_dir
}

if {$settings(captureForegroundWindow) || $settings(game) != "World of Warcraft"} {
    set skin 1
} else {
    set skin 0
}


# -- get/save sequence
trace add variable nextWindow write updateIndex

# wip for layouts
#Debug "desktop workarea [twapi::get_desktop_workarea]"
#Debug "display monitors [twapi::get_display_monitors -activeonly]"
#Debug "display info [twapi::get_multiple_display_monitor_info]"

MenuSetup

# Make it so the code can be reloaded without errors
if {![winfo exists .logo]} {
    font create WOBBold {*}[font actual [::ttk::style lookup TButton -font]]
    font configure WOBBold -weight bold
    UISetup
    set mouseTrackOn ""
    updateIndex
    # Save settings once
    SaveSettings
}

# First launch: wide enough for the menu bar to fit on one line (can still be made narrower)
proc FitMenuBar {} {
    update idletasks
    # Windows menu bar items are their label plus about one character and a pixel on each side
    set pad [expr {2*[font measure TkMenuFont 0]+2}]
    set w $pad
    for {set i 0} {$i <= [.mbar index end]} {incr i} {
        if {[.mbar type $i] eq "cascade"} {
            set w [expr {$w + [font measure TkMenuFont [.mbar entrycget $i -label]] + $pad}]
        }
    }
    if {$w > [winfo reqwidth .]} {
        Debug "Widening main window from [winfo reqwidth .] to $w for the menu bar"
        wm geometry . ${w}x[winfo reqheight .]
    }
}

# --- main ---
puts "WOB2027 $vers started..."
Defer 100 FindExisting
set bottomText "WOB2027 $vers"
wm state . normal
if {![RememberGeometry . mainWindowGeometry 1]} {
    FitMenuBar
}
# -debug console position (in its own interpreter)
if {$forceDebug && ![catch {console eval {winfo exists .}}]} {
    if {[info exists settings(consoleGeometry)] && [GeometryOnScreen $settings(consoleGeometry)]} {
        catch {console eval [list wm geometry . $settings(consoleGeometry)]}
    }
    catch {console eval {bind . <Configure> {consoleinterp eval [list set settings(consoleGeometry) [wm geometry .]]}}}
}

# in front and active, like any app just started
Defer 150 {raise .; focus -force .}
if {$settings(numWindows)==0} {
    Debug "No layout setup, opening layout"
    Defer 250 {.bwl invoke}
}

if {$isUpdate} {
    # Do update stuff
    Debug "Update detected ($oldVersion to $previousVersion to $vers)"
    set isUpdate 0
} else {
    if {[expr {([clock seconds]-$settings(lastUpdateChecked))>2*24*3600}]} {
        Debug "Last update check $settings(lastUpdateChecked) - checking for updates in 1s"
        Defer 1000 {CheckForUpdates 1}
    }
}

# startup auto mouse ove
if {$settings(mouseFocusOnAtStart)} {
    set mouseFollow 1
    UpdateMouseFollow
}
if {$settings(clipboardAtStart)} {
    Defer 200 ClipboardManager
}
# Mouse tracking/auto pause and auto capture
Defer 350 PeriodicChecks
Defer 400 MirrorsRebuild
