; Switches for optional features of nk.  They are constants: the code of
; a feature that is off is left out of the program.
nk_features {
    %option ignore_unused

    ; for tests on hardware: at its start the program opens the main file
    ; of nk.conf and builds it, with no key pressed
    const bool AUTOSTART = false

    ; for tests: a second connection, to a control program (nkctl.py of
    ; prog8nkd) that types keys into nk and reads its screen: src/nk_agent.p8
    const bool AGENT = false
}
