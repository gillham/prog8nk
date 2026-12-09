; nk's switches for the autostart test build (make test-auto): as
; src/nk_features.p8, with AUTOSTART on.  It has to have every constant of
; that file.
nk_features {
    %option ignore_unused

    ; for tests on hardware: at its start the program opens the main file
    ; of nk.conf and builds it, with no key pressed
    const bool AUTOSTART = true

    ; for tests: a second connection, to a control program (nkctl.py of
    ; prog8nkd) that types keys into nk and reads its screen: src/nk_agent.p8
    const bool AGENT = false
}
