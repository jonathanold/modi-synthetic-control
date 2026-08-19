********************************************************************************
* 01_getdata.do -- download the two datasets everything else is built from.
*
*   pwt110.dta         Penn World Table 11.0, the release the authors use.
*                      Feenstra, Inklaar and Timmer (2015), AER 105(10).
*                      DataverseNL doi:10.34894/FABVLR, file 554030.
*
*   income_panel.dta   the authors' own income panel, from their replication
*                      package at github.com/rgrier88/modi-promises-replication.
*                      Used twice: once to check that the rebuild from raw PWT
*                      reproduces their data, and once to reproduce the number
*                      their own package produces.
*
* Both are re-downloaded only if missing, so re-running the master file is cheap.
********************************************************************************

display as text _n "{hline 78}"
display as text "01_getdata.do"
display as text "{hline 78}"

capture confirm file "$raw/pwt110.dta"
if _rc {
    display as text "  downloading Penn World Table 11.0 (3.7 MB) ..."
    copy "https://dataverse.nl/api/access/datafile/554030" "$raw/pwt110.dta", replace
}
else {
    display as text "  pwt110.dta already present"
}

capture confirm file "$raw/income_panel.dta"
if _rc {
    display as text "  downloading the authors' income panel ..."
    copy "https://raw.githubusercontent.com/rgrier88/modi-promises-replication/main/data/income_panel.dta" ///
         "$raw/income_panel.dta", replace
}
else {
    display as text "  income_panel.dta already present"
}

* Fail loudly here rather than three files later.
foreach f in pwt110 income_panel {
    capture use "$raw/`f'.dta", clear
    if _rc {
        display as error "  `f'.dta did not download or is not readable."
        display as error "  PWT 11.0 can also be fetched by hand from"
        display as error "    https://www.rug.nl/ggdc/productivity/pwt/"
        exit 601
    }
    display as text "  `f'.dta: " _N " observations"
}
