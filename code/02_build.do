********************************************************************************
* 02_build.do -- rebuild the authors' data from raw PWT, check it against theirs,
*                and build the panels every later file uses.
*
* THE VALIDATION GATE.  The authors ship a single income variable, `rgdppc', and
* do not say which PWT series it is.  This file re-derives it as
*
*     rgdppc == rgdpe / pop      (expenditure-side real GDP at chained PPPs)
*
* and stops if that identity fails, together with the four predictors.  That
* check is the licence for every sentence in the post that begins "I re-run the
* authors' code".  Their panel is stored in Stata `float' (about seven
* significant digits), so agreement to 1e-6 in relative terms is exact
* agreement; anything larger would mean a different variable.
*
* PANELS WRITTEN TO data/
*
*   p14.dta    the authors' own 14 donors plus India, carrying both real-GDP
*              concepts side by side:
*                  rgdppc_e  = rgdpe/pop    expenditure-side, chained PPPs (paper)
*                  rgdppc_na = rgdpna/pop   constant national prices
*   p53.dta    every country with complete 1984-2023 data and a population of at
*              least 20 million in 2013, the last pre-treatment year
*   p129.dta   every country with complete 1984-2023 data, no size restriction
*   p14g.dta   p14 with the outcome replaced by the annual growth rate
*
* "Complete" means non-missing in EVERY year 1984-2023 on both income concepts
* and all four predictors.  The same screen defines all three pools, so the
* ladder is strictly nested: p14 within p53 within p129.  That nesting is what
* licenses the claim in the post that a wider pool leaves the algorithm free to
* rebuild the authors' own Frankenstein India if it really is the best fit.
********************************************************************************

display as text _n "{hline 78}"
display as text "02_build.do"
display as text "{hline 78}"

*-------------------------------------------------------------------------------
* 1.  Raw PWT 11.0 -> the two income concepts and the four predictors.
*-------------------------------------------------------------------------------
use "$raw/pwt110.dta", clear
keep if inrange(year, 1984, 2023)

rename countrycode iso3code
replace iso3code = strtrim(iso3code)

gen double rgdppc_e  = rgdpe  / pop
gen double rgdppc_na = rgdpna / pop
label var rgdppc_e  "Expenditure-side real GDP per capita, chained PPPs (2021 USD)"
label var rgdppc_na "Real GDP per capita at constant national prices (2021 USD)"

keep iso3code year pop rgdppc_e rgdppc_na csh_g hc csh_x csh_i
sort iso3code year
tempfile pwt
save `pwt'

*-------------------------------------------------------------------------------
* 2.  The validation gate.
*-------------------------------------------------------------------------------
use "$raw/income_panel.dta", clear
replace iso3code = strtrim(iso3code)
keep iso3code year rgdppc csh_g hc csh_x csh_i
rename (csh_g hc csh_x csh_i) (csh_g_a hc_a csh_x_a csh_i_a)
merge 1:1 iso3code year using `pwt', keep(match master)

quietly count if _merge != 3
if r(N) > 0 {
    display as error "  FAIL: the authors' panel does not merge onto PWT 11.0 one to one"
    exit 459
}

display as text _n "  VALIDATION GATE -- the authors' panel re-derived from raw PWT 11.0"

gen double reldev = abs(rgdppc - rgdppc_e) / rgdppc_e
quietly summarize reldev
display as text "    rgdppc vs rgdpe/pop : max relative deviation " %8.1e r(max) _c
if r(max) > 1e-6 {
    display as error "   FAIL: the authors' rgdppc is not rgdpe/pop"
    exit 459
}
display as text "   OK (float precision)"

foreach v in csh_g hc csh_x csh_i {
    gen double d_`v' = abs(`v'_a - `v')
    quietly summarize d_`v'
    display as text "    " %-6s "`v'" "              : max absolute deviation " %8.1e r(max) _c
    if r(max) > 1e-6 {
        display as error "   FAIL"
        exit 459
    }
    display as text "   OK"
}

* For contrast, and because the post turns on the distinction: how far the
* national-accounts series sits from the one the paper uses.
gen double reldev_na = abs(rgdppc - rgdppc_na) / rgdppc_na
quietly summarize reldev_na
display as text "    (rgdpna/pop differs from the paper's series by " ///
                %4.1f 100*r(mean) "% on average)"

*-------------------------------------------------------------------------------
* 3.  Completeness screen and the three donor pools.
*-------------------------------------------------------------------------------
use `pwt', clear

gen byte ok = !missing(rgdppc_e, rgdppc_na, csh_g, hc, csh_x, csh_i)
bysort iso3code (year): egen byte nyears = total(ok)
gen byte complete = nyears == 40
drop ok nyears

gen double pop13 = pop if year == 2013
bysort iso3code (year): egen double pop2013 = max(pop13)
drop pop13

* The authors' donor_core, verbatim from replication/code/income_results.do,
* plus India.
gen byte authors15 = inlist(iso3code,"IND","CHN","IDN","BGD","PAK","VNM","THA") ///
                   | inlist(iso3code,"PHL","EGY","BRA","MEX","TUR","ETH","ZAF") ///
                   | iso3code == "MYS"

quietly count if authors15 & !complete & year == 1984
if r(N) > 0 {
    display as error "  FAIL: one of the authors' 15 countries fails the completeness screen"
    exit 459
}

quietly levelsof iso3code if complete, local(pool129) clean
quietly levelsof iso3code if complete & pop2013 >= 20, local(pool53) clean
quietly levelsof iso3code if authors15, local(pool14) clean

foreach p in 14 53 129 {
    local n`p' : word count `pool`p''
}
display as text _n "  donor pools (countries including India):"
display as text "    p14  : `n14'"
display as text "    p53  : `n53'   (complete data and population >= 20m in 2013)"
display as text "    p129 : `n129'  (complete data)"

* Strict nesting is a claim the post makes; assert it rather than hope for it.
foreach c of local pool14 {
    if !strpos(" `pool53' ", " `c' ") | !strpos(" `pool129' ", " `c' ") {
        display as error "  FAIL: the donor-pool ladder is not nested (`c')"
        exit 459
    }
}

preserve
    keep if authors15
    sort iso3code year
    save "$data/p14.dta", replace
restore

preserve
    keep if complete & pop2013 >= 20
    sort iso3code year
    save "$data/p53.dta", replace
restore

preserve
    keep if complete
    sort iso3code year
    save "$data/p129.dta", replace
restore

*-------------------------------------------------------------------------------
* 4.  Growth panel: the authors' pool, outcome replaced by the growth rate.
*
* A growth rate needs a lagged level, so this panel starts in 1985 rather than
* 1984.  Everything else about the specification is unchanged.
*-------------------------------------------------------------------------------
use "$data/p14.dta", clear
egen id = group(iso3code)
tsset id year
gen double g_e = 100 * (rgdppc_e / L.rgdppc_e - 1)
label var g_e "Annual growth of expenditure-side real GDP per capita (%)"
keep if year >= 1985
quietly count if missing(g_e)
if r(N) > 0 {
    display as error "  FAIL: missing growth rate in the growth panel"
    exit 459
}
drop id
sort iso3code year
save "$data/p14g.dta", replace

display as text _n "  p14g.dta: growth panel, 1985-2023, g_e = 100*(rgdppc_e[t]/rgdppc_e[t-1]-1)"
display as result "02_build.do complete"
