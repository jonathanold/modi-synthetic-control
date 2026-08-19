********************************************************************************
* 04_results.do -- every figure and every number the post reports.
*
* Reads the estimates 03_estimate.do saved in output/gaps and writes six figures
* to output/figures.  Nothing here re-estimates anything, so this file runs in
* under a minute and can be re-run on its own as often as you like.
*
* Each number the post states is printed next to the value the post prints, and
* the file ends with either "every number in the post reproduces" or a list of
* mismatches.  Tolerances are set at the precision the post quotes: a number
* written as "996 dollars" is checked to the dollar, one written as "4.8%" to a
* tenth of a point.  That check is what stops a changed specification from
* quietly leaving a stale number in the text.
*
*   Figure 1   the paper's result, rebuilt from raw PWT 11.0
*   Figure 2   the same design on three pools of candidate countries
*   Figure 3   what the synthetic India is made of, pool by pool
*   Figure 4   fitting growth rates rather than income levels
*   Figure 5   the two real-GDP concepts the Penn World Table publishes
*   Figure 6   the 2008 date placebo, and Pakistan treated in 2014
********************************************************************************

display as text _n "{hline 78}"
display as text "04_results.do"
display as text "{hline 78}"

global NFAIL = 0
global FAILS ""

********************************************************************************
* Helpers.  -synth- writes one file per run holding the two fitted series
* (_time, _Y_treated, _Y_synthetic) and the donor weights (_Co_Number,
* _W_Weight) side by side, padded with missings.  These programs pull the pieces
* out of that layout so the rest of the file reads as arithmetic.
********************************************************************************

* chk "label" got want tol [format]   -- want may be "." to print without checking
capture program drop chk
program define chk
    args lab got want tol fmt
    if "`fmt'" == "" {
        local fmt "%12.2f"
    }
    if "`want'" == "" | "`want'" == "." {
        display as text "  " %-52s "`lab'" "  " `fmt' (`got')
        exit
    }
    local ok = abs((`got') - (`want')) <= `tol'
    display as text "  " %-52s "`lab'" "  " `fmt' (`got') ///
        "   post: " `fmt' (`want') "   " _continue
    if `ok' {
        display as result "OK"
    }
    else {
        display as error "MISMATCH"
        global NFAIL = $NFAIL + 1
        global FAILS `"$FAILS "`lab'""'
    }
end

* gapdata <stub>   -- leaves year / actual / synth_ / gap in memory
capture program drop gapdata
program define gapdata
    args stub
    use "$gaps/`stub'.dta", clear
    keep _time _Y_treated _Y_synthetic
    drop if missing(_time)
    rename (_time _Y_treated _Y_synthetic) (year actual synth_)
    gen double gap = actual - synth_
    sort year
end

* getgap <stub> <year>   ->   r(gap), r(actual)
capture program drop getgap
program define getgap, rclass
    args stub yr
    preserve
    gapdata `stub'
    quietly summarize gap    if year == `yr', meanonly
    local g = r(mean)
    quietly summarize actual if year == `yr', meanonly
    local a = r(mean)
    restore
    return scalar gap    = `g'
    return scalar actual = `a'
end

* prermspe <stub> <last pre-treatment year>   ->   r(rmspe)
capture program drop prermspe
program define prermspe, rclass
    args stub preend
    preserve
    gapdata `stub'
    quietly generate double g2 = gap^2
    quietly summarize g2 if year <= `preend', meanonly
    local v = sqrt(r(mean))
    restore
    return scalar rmspe = `v'
end

* wts <stub>   -- leaves iso3code / weight in memory, largest first.  Weights
* below half a percentage point are numerical dust, not ingredients.  The donor
* ids -synth- reports come from `egen id = group(iso3code)', so they have to be
* mapped back through the crosswalk 03_estimate.do saved with each run.
capture program drop wts
program define wts
    args stub
    use "$gaps/`stub'.dta", clear
    keep _Co_Number _W_Weight
    drop if missing(_Co_Number)
    rename (_Co_Number _W_Weight) (id weight)
    merge 1:1 id using "$gaps/xw_`stub'.dta", keep(match) nogenerate
    drop if weight < 0.005
    drop id
    gsort -weight
end

* showrecipe <stub>   -- one line, "ETH 42%, CHN 30%, ..."
capture program drop showrecipe
program define showrecipe
    args stub
    preserve
    wts `stub'
    local out ""
    forvalues r = 1/`=_N' {
        local c = iso3code[`r']
        local p : display %4.0f (100*weight[`r'])
        local p = trim("`p'")
        if "`out'" == "" {
            local out "`c' `p'%"
        }
        else {
            local out "`out', `c' `p'%"
        }
    }
    display as text "  recipe: `out'"
    restore
end

* getwt <stub> <iso>   ->   r(wt), in per cent
capture program drop getwt
program define getwt, rclass
    args stub iso
    preserve
    wts `stub'
    quietly count if iso3code == "`iso'"
    local w = 0
    if r(N) {
        quietly summarize weight if iso3code == "`iso'", meanonly
        local w = 100 * r(mean)
    }
    restore
    return scalar wt = `w'
end

* cagr <iso> <y0> <y1> <var>   ->   r(g), average annual growth in per cent
capture program drop cagr
program define cagr, rclass
    args iso y0 y1 var
    quietly summarize `var' if iso3code == "`iso'" & year == `y0', meanonly
    local a = r(mean)
    quietly summarize `var' if iso3code == "`iso'" & year == `y1', meanonly
    local b = r(mean)
    return scalar g = 100 * ((`b'/`a')^(1/(`y1'-`y0')) - 1)
end

********************************************************************************
display as text _n "{hline 78}"
display as text "THE COMPARISON PROBLEM -- growth in the decade before and after 2014"
display as text "{hline 78}"
* The opening paragraph of the post: the same ten years of Indian growth look
* good or bad depending only on what they are held against.
********************************************************************************
use "$data/p14.dta", clear

cagr IND 2013 2023 rgdppc_e
local v = r(g)
chk "India, real income per head, 2013-2023 (% a year)"    `v'  4.8 0.05 "%12.2f"
cagr IND 2003 2013 rgdppc_e
local v = r(g)
chk "India, real income per head, 2003-2013 (% a year)"    `v'  7.4 0.05 "%12.2f"
cagr PAK 2013 2023 rgdppc_e
local v = r(g)
chk "Pakistan, real income per head, 2013-2023 (% a year)" `v'  1.5 0.05 "%12.2f"

* India's own 2011-13 slowdown, kept for the two-GDP-concepts section below.
foreach c in e na {
    foreach y in 11 12 13 {
        quietly summarize rgdppc_`c' if iso3code == "IND" & year == 20`y', meanonly
        local `c'`y' = r(mean)
    }
}

********************************************************************************
display as text _n "{hline 78}"
display as text "FIGURE 1 -- the paper's result, rebuilt from raw PWT 11.0"
display as text "{hline 78}"
********************************************************************************
getgap lvl14_e 2023
local g23 = r(gap)
local y23 = r(actual)
local sh23 = 100 * `g23' / `y23'
chk "2023 gap, India minus Frankenstein India (USD)" `g23'  -996 1   "%12.0f"
chk "   as a share of India's 2023 income (%)"       `sh23'  -11 0.5 "%12.1f"

getgap lvl14_e 2013
local g13 = r(gap)
local shpre = 100 * `g13' / `g23'
chk "2013 gap, already open before Modi (USD)" `g13'  -195 1 "%12.0f"
chk "   as a share of the 2023 gap (%)"        `shpre'  20 2 "%12.0f"

prermspe lvl14_e 2013
local rm14 = r(rmspe)
chk "pre-treatment RMSPE (USD)" `rm14' . 0 "%12.1f"

local g23s : display %6.0f `g23'
local g23s = trim("`g23s'")

gapdata lvl14_e
twoway (line actual year, lcolor(black) lwidth(medthick))                      ///
       (line synth_ year, lcolor(cranberry) lpattern(dash) lwidth(medthick)),  ///
    xline(2013.5, lpattern(shortdash) lcolor(gs8))                             ///
    text(9600 2013 "Modi elected, 2014", place(w) size(small) color(gs6))      ///
    legend(order(1 "India" 2 "Frankenstein India") ring(0) pos(11) cols(1)     ///
           region(lstyle(none)))                                               ///
    ytitle("Real income per capita (2021 USD)") xtitle("Year")                 ///
    title("India and Frankenstein India", size(medium))                        ///
    subtitle("2023 gap: `g23s' dollars per person")                            ///
    graphregion(color(white)) plotregion(lstyle(none))
graph export "$figures/fig1_headline.png", replace width(2000)
display as result "  wrote $figures/fig1_headline.png"

********************************************************************************
display as text _n "{hline 78}"
display as text "FIGURE 2 -- widening the pool of candidate countries"
display as text "{hline 78}"
* The pools are nested, so the algorithm is always free to rebuild the authors'
* own Frankenstein India if it really does fit best.
********************************************************************************
local stubs  lvl14_e lvl53_e lvl129_e
local titles `" "The authors' 14 countries" "53 countries (population >= 20m)" "129 countries (all with data)" "'
local wants  -996 39 641
local nneg = 0
local i = 0
foreach s of local stubs {
    local ++i
    local t    : word `i' of `titles'
    local want : word `i' of `wants'
    display as text _n "  `t'"

    getgap `s' 2023
    local g = r(gap)
    chk "   2023 gap (USD)" `g' `want' 1 "%12.0f"
    if `g' < 0 {
        local ++nneg
    }
    prermspe `s' 2013
    local rm`i' = r(rmspe)
    chk "   pre-treatment RMSPE (USD, lower = better fit)" `rm`i'' . 0 "%12.1f"

    local gs : display %6.0f `g'
    local gs = trim("`gs'")

    * Only the first panel carries the legend, so -graph combine- does not
    * repeat it three times.
    if `i' == 1 {
        local leg legend(order(1 "India" 2 "Frankenstein India") rows(1) region(lstyle(none)))
    }
    else {
        local leg legend(off)
    }

    gapdata `s'
    twoway (line actual year, lcolor(black) lwidth(medthick))                    ///
           (line synth_ year, lcolor(cranberry) lpattern(dash) lwidth(medthick)), ///
        xline(2013.5, lpattern(shortdash) lcolor(gs8))                           ///
        `leg'                                                                    ///
        ytitle("2021 USD") xtitle("Year") ylabel(2000(2000)10000)                ///
        title(`"`t'"', size(medsmall))                                           ///
        subtitle("2023 gap: `gs'", size(small))                                  ///
        graphregion(color(white)) plotregion(lstyle(none))                       ///
        name(g`i', replace) nodraw
}
graph combine g1 g2 g3, rows(1) ycommon graphregion(color(white)) ///
    title("Widening the pool of candidate countries", size(medium))
graph export "$figures/fig2_pools.png", replace width(2400)
graph drop g1 g2 g3
display as result "  wrote $figures/fig2_pools.png"

display as text ""
chk "fit improves when the pool widens to 53 (RMSPE drop, USD)" `=`rm1'-`rm2'' . 0 "%12.1f"

********************************************************************************
display as text _n "{hline 78}"
display as text "FIGURE 3 -- what Frankenstein India is made of"
display as text "{hline 78}"
* Three or four countries carry at least 80 per cent of the weight in every
* case, and the recipe changes completely when the pool widens: Ethiopia is the
* single largest ingredient in the authors' pool and drops out of both wider
* ones.
********************************************************************************
display as text _n "  The authors' 14 countries"
showrecipe lvl14_e
foreach iso in ETH CHN BGD {
    getwt lvl14_e `iso'
    local w = r(wt)
    local want = cond("`iso'" == "ETH", 40, cond("`iso'" == "CHN", 30, 20))
    chk "   weight on `iso' (%)" `w' `want' 2.5 "%12.0f"
}
getwt lvl14_e PAK
local wpak = r(wt)
getwt lvl14_e PHL
display as text "  'a pinch of Pakistan and the Philippines': PAK " ///
    %3.0f `wpak' "%, PHL " %3.0f r(wt) "%"
display as text _n "  53 countries"
showrecipe lvl53_e
display as text _n "  129 countries"
showrecipe lvl129_e

getwt lvl14_e ETH
local e1 = r(wt)
getwt lvl53_e ETH
local e2 = r(wt)
getwt lvl129_e ETH
display as text _n "  Ethiopia's weight: 14-pool " %3.0f `e1' "%, 53-pool " ///
    %3.0f `e2' "%, 129-pool " %3.0f r(wt) "%"

tempfile allw
local first = 1
local i = 0
foreach s in lvl14_e lvl53_e lvl129_e {
    local ++i
    preserve
    wts `s'
    gen byte pool = `i'
    label define poollab 1 "Authors' 14" 2 "53 countries" 3 "129 countries", replace
    label values pool poollab
    gen double pct = 100 * weight
    if `first' {
        save `allw', replace
        local first = 0
    }
    else {
        append using `allw'
        save `allw', replace
    }
    restore
}
use `allw', clear
graph hbar (sum) pct, over(iso3code, sort(1) descending label(labsize(vsmall))) ///
    by(pool, rows(1) note("") graphregion(color(white))                          ///
       title("What Frankenstein India is made of", size(medium)))                ///
    ytitle("Weight (%)") bar(1, color(navy)) graphregion(color(white))
graph export "$figures/fig3_weights.png", replace width(2400)
display as result "  wrote $figures/fig3_weights.png"

********************************************************************************
display as text _n "{hline 78}"
display as text "FIGURE 4 -- fitting growth rates instead of levels"
display as text "{hline 78}"
* Same treated unit, same 14 candidate countries, same lag years, same
* covariates, same treatment year.  The outcome is the only substitution.
********************************************************************************
gapdata grw14_e
quietly summarize gap if year >= 2014, meanonly
local pp = r(mean)
chk "mean gap after 2014 (percentage points a year)" `pp' 0.44 0.005 "%12.2f"
showrecipe grw14_e

local gisos VNM PAK CHN BGD ETH
local gwant 41  33  13  11  2
local i = 0
foreach iso of local gisos {
    local ++i
    local want : word `i' of `gwant'
    getwt grw14_e `iso'
    chk "   weight on `iso' (%)" `r(wt)' `want' 0.6 "%12.0f"
}

* Both growth paths are compounded forward from India's own 2013 income, which
* is how the post turns percentage points a year into dollars.  The right-hand
* panel is therefore a restatement of the left-hand one, not a second estimate.
getgap lvl14_e 2013
local anchor = r(actual)
getgap lvl14_e 2023
local ind23 = r(actual)

gapdata grw14_e
gen double lvl_india = .
gen double lvl_frank = .
quietly replace lvl_india = `anchor' if year == 2013
quietly replace lvl_frank = `anchor' if year == 2013
forvalues y = 2014/2023 {
    quietly replace lvl_india = lvl_india[_n-1] * (1 + actual/100) if year == `y'
    quietly replace lvl_frank = lvl_frank[_n-1] * (1 + synth_/100) if year == `y'
}
quietly summarize lvl_india if year == 2023, meanonly
local li = r(mean)
quietly summarize lvl_frank if year == 2023, meanonly
local lf = r(mean)

* Identity check: compounding India's OWN growth rates has to rebuild India's
* own income path.  If it does not, the two panels are not the same object and
* the dollar figure means nothing.
chk "identity check: growth rates rebuild India's income path" `=abs(`li'-`ind23')' 0 0.01 "%12.6f"
chk "2023: India ahead of the growth-fitted twin (USD)"        `=`li'-`lf''    309 1    "%12.0f"

twoway (line actual year, lcolor(black) lwidth(medthick))                      ///
       (line synth_ year, lcolor(cranberry) lpattern(dash) lwidth(medthick)),  ///
    xline(2013.5, lpattern(shortdash) lcolor(gs8)) yline(0, lcolor(gs12))      ///
    legend(order(1 "India" 2 "Frankenstein India") rows(1) region(lstyle(none))) ///
    ytitle("Annual growth of income per capita (%)") xtitle("Year")            ///
    title("What the algorithm is asked to fit", size(medsmall))                ///
    graphregion(color(white)) plotregion(lstyle(none)) name(gA, replace) nodraw

twoway (line lvl_india year, lcolor(black) lwidth(medthick))                     ///
       (line lvl_frank year, lcolor(cranberry) lpattern(dash) lwidth(medthick)), ///
    legend(off) ytitle("2021 USD") xtitle("Year")                                ///
    title("What those growth rates imply for income", size(medsmall))            ///
    subtitle("both compounded forward from India's 2013 income", size(vsmall))   ///
    graphregion(color(white)) plotregion(lstyle(none)) name(gB, replace) nodraw

graph combine gA gB, rows(1) graphregion(color(white)) ///
    title("Fitting growth rates instead of levels", size(medium))
graph export "$figures/fig4_growth.png", replace width(2400)
graph drop gA gB
display as result "  wrote $figures/fig4_growth.png"

********************************************************************************
display as text _n "{hline 78}"
display as text "FIGURE 5 -- the two real-GDP concepts"
display as text "{hline 78}"
* Left   expenditure-side GDP at chained PPPs, the series the paper uses.
* Right  GDP at constant national prices, the series Feenstra, Inklaar and
*        Timmer (2015) recommend when the question is about growth.
* Six specifications in all; the paper's own is the only one that ends negative.
********************************************************************************
local stubs lvl14_na lvl53_na lvl129_na
local labs  `" "Authors' 14" "Population >= 20m (53)" "Everyone with data (129)" "'
local i = 0
foreach s of local stubs {
    local ++i
    local lab : word `i' of `labs'
    display as text _n "  `lab', GDP at constant national prices"
    getgap `s' 2023
    local g = r(gap)
    if `i' == 1 {
        chk "   2023 gap (USD)" `g' 471 1 "%12.0f"
    }
    else {
        chk "   2023 gap (USD)" `g' . 0 "%12.0f"
    }
    if `g' < 0 {
        local ++nneg
    }
    prermspe `s' 2013
    chk "   pre-treatment RMSPE (USD)" `r(rmspe)' . 0 "%12.1f"
    showrecipe `s'
}
display as text ""
chk "negative 2023 gaps among the six specifications" `nneg' 1 0 "%12.0f"

chk "India 2011-13 growth, expenditure-side (%)" `=100*(`e13'/`e11'-1)' 7.0 0.05 "%12.1f"
chk "India 2013 alone, expenditure-side (%)"     `=100*(`e13'/`e12'-1)' 1.7 0.05 "%12.1f"
chk "India 2011-13 growth, national prices (%)"  `=100*(`na13'/`na11'-1)' 9.2 0.05 "%12.1f"
chk "India 2013 alone, national prices (%)"      `=100*(`na13'/`na12'-1)' 5.0 0.05 "%12.1f"

tempfile allg
local first = 1
foreach s in lvl14_e lvl53_e lvl129_e lvl14_na lvl53_na lvl129_na {
    preserve
    gapdata `s'
    keep year gap
    gen byte concept = cond(strpos("`s'", "_na"), 2, 1)
    gen byte pool = cond(strpos("`s'", "lvl14"), 1, cond(strpos("`s'", "lvl53"), 2, 3))
    if `first' {
        save `allg', replace
        local first = 0
    }
    else {
        append using `allg'
        save `allg', replace
    }
    restore
}
use `allg', clear
label define conlab 1 "Expenditure-side, chained PPPs (the paper)" ///
                    2 "Constant national prices", replace
label values concept conlab
reshape wide gap, i(year concept) j(pool)

twoway (line gap1 year, lcolor(navy) lwidth(medthick))                              ///
       (line gap2 year, lcolor(orange) lpattern(dash) lwidth(medthick))             ///
       (line gap3 year, lcolor(forest_green) lpattern(shortdash) lwidth(medthick)), ///
    by(concept, rows(1) note("") graphregion(color(white))                          ///
       title("India minus Frankenstein India", size(medium)))                       ///
    xline(2013.5, lpattern(shortdash) lcolor(gs8)) yline(0, lcolor(gs10))           ///
    legend(order(1 "Authors' 14" 2 "53 countries" 3 "129 countries") rows(1))       ///
    ytitle("2021 USD") xtitle("Year") graphregion(color(white))
graph export "$figures/fig5_concepts.png", replace width(2400)
display as result "  wrote $figures/fig5_concepts.png"

********************************************************************************
display as text _n "{hline 78}"
display as text "FIGURE 6 -- the same design where there is nothing to find"
display as text "{hline 78}"
* Left   the treatment date moved from 2014 to 2008, nothing else changed.  By
*        2013, the last year before Modi took office, India is already well
*        below its synthetic twin.
* Right  Pakistan treated in 2014, on the 53-country pool with India dropped
*        from the donors, since under the paper's own claim India is treated
*        after 2014 and cannot serve as a clean donor.
********************************************************************************
* -synth- fits on pre-treatment data only, so truncating the sample ten years
* after the placebo date, as the authors truncate their own placebo, cannot move
* the weights.  If this check ever fails, something else changed too.
tempfile wfull
preserve
wts pl08_e
rename weight w_full
save `wfull', replace
wts pl08_trunc
rename weight w_trunc
merge 1:1 iso3code using `wfull', nogenerate
quietly generate double d = abs(w_full - w_trunc)
quietly summarize d, meanonly
chk "truncation check: weights identical with the sample cut at 2017" `r(max)' 0 1e-9 "%12.2e"
restore

prermspe pl08_e 2007
chk "2008 placebo: pre-treatment RMSPE, 1984-2007 (USD)" `r(rmspe)' . 0 "%12.1f"
getgap pl08_e 2013
chk "2013 gap -- last post-placebo year still pre-Modi (USD)" `r(gap)' -446 1 "%12.0f"
getgap pl08_e 2014
chk "2014 gap (USD)" `r(gap)' -673 1 "%12.0f"
showrecipe pl08_e
getgap lvl14_e 2019
chk "for the matched five-year comparison: 2014 design at 2019" `r(gap)' -594 1 "%12.0f"

display as text ""
prermspe pak14_e 2013
chk "Pakistan, authors' 14-country pool: pre-treatment RMSPE" `r(rmspe)' 216 1 "%12.1f"
chk "   India's own fit on the same pool, for scale (USD)"    `rm14'      60 1 "%12.1f"
prermspe pak53_e 2013
chk "Pakistan, 53-country pool: pre-treatment RMSPE (USD)"    `r(rmspe)'  71 1 "%12.1f"
getgap pak53_e 2023
local gp = r(gap)
local yp = r(actual)
chk "Pakistan's 2023 gap, 53-country pool (USD)"  `gp'          -1313 1   "%12.0f"
chk "   as a share of Pakistan's 2023 income (%)" `=100*`gp'/`yp''  -24 0.5 "%12.0f"
chk "   India's, for comparison (%)"              `sh23'           -11 0.5 "%12.0f"
showrecipe pak53_e

gapdata pl08_e
twoway (line actual year, lcolor(black) lwidth(medthick))                       ///
       (line synth_ year, lcolor(cranberry) lpattern(dash) lwidth(medthick)),   ///
    xline(2007.5, lpattern(shortdash) lcolor(gs8))                              ///
    xline(2013.5, lpattern(dot) lcolor(gs8))                                    ///
    legend(order(1 "India" 2 "Synthetic India") rows(1) region(lstyle(none)))   ///
    ytitle("2021 USD") xtitle("Year")                                           ///
    title("India, pretending Modi arrived in 2008", size(medsmall))             ///
    subtitle("dotted line marks 2013, still before Modi", size(vsmall))         ///
    graphregion(color(white)) plotregion(lstyle(none)) name(gA, replace) nodraw

gapdata pak53_e
twoway (line actual year, lcolor(black) lwidth(medthick))                       ///
       (line synth_ year, lcolor(cranberry) lpattern(dash) lwidth(medthick)),   ///
    xline(2013.5, lpattern(shortdash) lcolor(gs8))                              ///
    legend(order(1 "Pakistan" 2 "Synthetic Pakistan") rows(1) region(lstyle(none))) ///
    ytitle("2021 USD") xtitle("Year")                                           ///
    title("Pakistan, treated in 2014", size(medsmall))                          ///
    subtitle("53-country pool, India dropped from the donors", size(vsmall))    ///
    graphregion(color(white)) plotregion(lstyle(none)) name(gB, replace) nodraw

graph combine gA gB, rows(1) graphregion(color(white)) ///
    title("The same design, applied where there is nothing to find", size(medium))
graph export "$figures/fig6_placebos.png", replace width(2400)
graph drop gA gB
display as result "  wrote $figures/fig6_placebos.png"

********************************************************************************
display as text _n "{hline 78}"
display as text "TWO THINGS WITH NO FIGURE ATTACHED"
display as text "{hline 78}"
********************************************************************************

* 1.  Why a good pre-2014 fit is easy: income levels all trend upwards, and any
*     two trending series correlate.  Growth rates do not.
use "$data/p14.dta", clear
keep iso3code year rgdppc_e
reshape wide rgdppc_e, i(year) j(iso3code) string
tsset year
foreach v of varlist rgdppc_e* {
    local iso = subinstr("`v'", "rgdppc_e", "", 1)
    quietly generate double g`iso' = `v'/L.`v' - 1
}
tempname pf
tempfile corrs
postfile `pf' double lvl double grw using `corrs', replace
foreach v of varlist rgdppc_e* {
    local iso = subinstr("`v'", "rgdppc_e", "", 1)
    if "`iso'" != "IND" {
        quietly correlate rgdppc_eIND `v' if inrange(year, 1984, 2013)
        local l = r(rho)
        quietly correlate gIND g`iso' if inrange(year, 1985, 2013)
        post `pf' (`l') (r(rho))
    }
}
postclose `pf'

use `corrs', clear
quietly count if lvl > 0.9
chk "levels: donors correlating with India above 0.9 (of 14)" `r(N)' 12 0 "%12.0f"
quietly summarize lvl, detail
chk "levels: median correlation with India, 1984-2013" `r(p50)' 0.96 0.005 "%12.3f"
quietly summarize grw, detail
local med = r(p50)
local mx  = r(max)
chk "growth: median correlation with India, 1985-2013" `med' 0.37 0.005 "%12.3f"
chk "growth: highest correlation with India"          `mx'  0.69 0.005 "%12.3f"

* 2.  Storage precision.  The authors' shipped panel holds income in Stata
*     `float', about seven significant digits.  Estimating the identical data at
*     full precision moves the headline result by a fifth.
display as text ""
getgap aut14_e 2023
chk "authors' shipped panel, their own command, 2023 gap (USD)" `r(gap)' -807 1 "%12.0f"
getgap flt14_e 2023
local gflt = r(gap)
local dif  = abs(`g23' - `gflt')
chk "rebuild recast to Stata float, 2023 gap (USD)"  `gflt' -807 1 "%12.0f"
chk "rebuild at full precision, 2023 gap (USD)"      `g23'  -996 1 "%12.0f"
chk "difference (USD)"                               `dif'   189 1 "%12.0f"
chk "   as a share of the full-precision effect (%)" `=100*`dif'/abs(`g23')' 19 1 "%12.0f"
display as text "  float storage:"
showrecipe flt14_e
display as text "  full precision:"
showrecipe lvl14_e

********************************************************************************
display as text _n "{hline 78}"
if $NFAIL == 0 {
    display as result "every number in the post reproduces"
}
else {
    display as error "$NFAIL MISMATCH(ES):"
    foreach f of global FAILS {
        display as error "  - `f'"
    }
}
display as text "{hline 78}"
