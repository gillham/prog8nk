; nk on the C64 keeps the editor's text in uilib's page store, its pages in
; the REU.  This file is used instead of uilib's own uilib_editstore.p8
; (the gap buffer) because src/c64 comes before uilib in -srcdirs.
%import uilib_pagestore
