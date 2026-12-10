; nk on the X16 keeps the editor's text in uilib's page store, its pages in
; banked RAM.  This file is used instead of uilib's own uilib_editstore.p8
; (the gap buffer) because src/cx16 comes before uilib in -srcdirs.
%import uilib_pagestore
