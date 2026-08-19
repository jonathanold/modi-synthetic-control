********************************************************************************
* 03_estimate.do -- every synthetic control the post reports, and nothing else.
*
* THE BENCHMARK.  The authors' main income specification, copied verbatim from
* replication/code/income_results.do:
*
*     synth rgdppc
*         rgdppc(1986) rgdppc(1991) rgdppc(1996)
*         rgdppc(2001) rgdppc(2006) rgdppc(2011)
*         csh_g hc csh_x csh_i,
*         trunit(`tr') trperiod(2014) nested
*
*   preceded by
*
*     keep if iso3code == "IND" | donor_core == 1
*     keep if year > 1983
*     egen id = group(iso3code)
*     tsset id year
*
* Three details of that command carry the whole replication and are reproduced
* exactly by the run_sc program below:
*
*   (1) SIX LAGS of the outcome at 1986, 1991, 1996, 2001, 2006, 2011 -- five-year
*       spacing, the last one three years before treatment.
*   (2) FOUR COVARIATES listed WITHOUT a year argument.  -synth- averages such a
*       predictor over the ENTIRE pre-treatment window, so csh_g, hc, csh_x and
*       csh_i enter as 1984-2013 means, not as any single year.
*   (3) `nested' -- the full outer optimisation over the predictor-weight matrix
*       V, not -synth-'s fast regression-based default.  The two give materially
*       different weights, so a run without `nested' is not comparable to the
*       paper.  EVERY run in this file is nested.
*
* Each run saves two files in output/gaps/:
*   <stub>.dta      -synth-'s own output: the treated and synthetic series by
*                   year (_time, _Y_treated, _Y_synthetic) and the donor weights
*                   (_Co_Number, _W_Weight)
*   xw_<stub>.dta   the id-to-ISO3 crosswalk for that run, since `egen id =
*                   group(iso3code)' renumbers whenever a country is dropped
*
* RUNS, and where each appears in the post
*   lvl14_e     Figures 1, 2 and 5    the paper's headline, rebuilt from raw PWT
*   lvl53_e     Figures 2 and 5       pool widened to population >= 20m
*   lvl129_e    Figures 2 and 5       pool widened to every country with data
*   lvl14_na    Figure 5              paper's pool, national-accounts series
*   lvl53_na    Figure 5
*   lvl129_na   Figure 5
*   grw14_e     Figure 4              outcome is the growth rate, pool unchanged
*   pl08_e      Figure 6 left         treatment date moved from 2014 to 2008
*   pl08_trunc  consistency check     same, sample truncated as the authors
*                                     truncate their own 2001 placebo
*   pak53_e     Figure 6 right        Pakistan treated in 2014, India dropped
*   pak14_e     fit diagnostic        the same on the authors' narrow pool
*   flt14_e     "rounding moves the answer by $189"
*   aut14_e     the authors' own shipped panel and exact command
*
* No randomization inference is run: the post reports point estimates and fit
* statistics only.
********************************************************************************

display as text _n "{hline 78}"
display as text "03_estimate.do"
display as text "{hline 78}"

capture program drop run_sc
program define run_sc
    syntax , Panel(string) Outcome(string) TRiso(string) TRPeriod(int) ///
             LAGs(numlist) STub(string)                                ///
             [DROPiso(string) MAXyear(int 2023) FLoat]

    use "$data/`panel'.dta", clear
    keep if year <= `maxyear'
    if "`dropiso'" != "" {
        drop if iso3code == "`dropiso'"
    }
    * The authors' shipped panel stores the income variable in Stata `float'
    * (about seven significant digits).  This option reproduces that rounding on
    * an otherwise identical rebuild, which isolates the effect of the storage
    * type from every other difference.
    if "`float'" != "" {
        recast float `outcome', force
    }

    egen id = group(iso3code)
    tsset id year

    preserve
        keep id iso3code
        duplicates drop
        save "$gaps/xw_`stub'.dta", replace
    restore

    quietly levelsof id if iso3code == "`triso'", local(tr)
    quietly levelsof id, local(allid)
    local n : word count `allid'

    * The authors' predictor list: six lags of the outcome, then the four
    * covariates bare, i.e. averaged over the whole pre-treatment window.
    local plist ""
    foreach L of numlist `lags' {
        local plist "`plist' `outcome'(`L')"
    }

    display as text _n "{hline 78}"
    display as text "RUN `stub': `triso' treated in `trperiod', outcome `outcome'"
    display as text "  pool `panel' (`n' units including the treated one)" ///
                    cond("`dropiso'" == "", "", ", `dropiso' dropped")     ///
                    cond("`float'"   == "", "", ", outcome recast to float")
    display as text "  predictors:`plist' csh_g hc csh_x csh_i"
    display as text "{hline 78}"

    synth `outcome' `plist' csh_g hc csh_x csh_i, ///
        trunit(`tr') trperiod(`trperiod') nested   ///
        keep("$gaps/`stub'") replace
end

local LAGS14 1986 1991 1996 2001 2006 2011

********************************************************************************
* 1-3.  The paper's series (rgdpe/pop) on the donor-pool ladder.
*       Run 1 is the paper's own specification, rebuilt from raw PWT 11.0.
********************************************************************************
run_sc, panel(p14)  outcome(rgdppc_e) triso(IND) trperiod(2014) lags(`LAGS14') stub(lvl14_e)
run_sc, panel(p53)  outcome(rgdppc_e) triso(IND) trperiod(2014) lags(`LAGS14') stub(lvl53_e)
run_sc, panel(p129) outcome(rgdppc_e) triso(IND) trperiod(2014) lags(`LAGS14') stub(lvl129_e)

********************************************************************************
* 4-6.  The same three pools, GDP at constant national prices.  Only the outcome
*       variable changes; the command is otherwise the authors'.
********************************************************************************
run_sc, panel(p14)  outcome(rgdppc_na) triso(IND) trperiod(2014) lags(`LAGS14') stub(lvl14_na)
run_sc, panel(p53)  outcome(rgdppc_na) triso(IND) trperiod(2014) lags(`LAGS14') stub(lvl53_na)
run_sc, panel(p129) outcome(rgdppc_na) triso(IND) trperiod(2014) lags(`LAGS14') stub(lvl129_na)

********************************************************************************
* 7.  Growth rates instead of levels, authors' pool, same lag years, same
*     covariates, same treatment year.  The outcome is the only substitution.
*
*     One consequence is unavoidable and worth stating: the growth panel starts
*     in 1985, so the four bare covariates are averaged over 1985-2013 rather
*     than 1984-2013.
********************************************************************************
run_sc, panel(p14g) outcome(g_e) triso(IND) trperiod(2014) lags(`LAGS14') stub(grw14_e)

********************************************************************************
* 8-9.  In-time placebo: treatment moved from 2014 to 2008.
*
*     The authors run their own in-time placebo (their Figure 8) as
*         drop if year > 2010
*         synth rgdppc rgdppc(1986) rgdppc(1991) rgdppc(1996) rgdppc(2000)
*               csh_g hc csh_x csh_i, trunit(`tr') trperiod(2001) nested
*     i.e. the same 1984 start, lags at roughly five-year spacing ending shortly
*     before the placebo date, and the sample truncated a decade after it.
*     Applying that convention to 2008 gives lags 1984, 1989, 1994, 1999, 2002
*     and 2005 -- six of them, the last three years before treatment.
*
*     Run 8 keeps the full sample so the gap can be read at 2013 and 2014.  Run 9
*     truncates at 2017, exactly ten post-treatment years, as the authors
*     truncate theirs.  -synth- fits on pre-treatment data only, so the two must
*     return identical weights; 10_numbers.do checks that they do.
********************************************************************************
run_sc, panel(p14) outcome(rgdppc_e) triso(IND) trperiod(2008) ///
    lags(1984 1989 1994 1999 2002 2005) stub(pl08_e)
run_sc, panel(p14) outcome(rgdppc_e) triso(IND) trperiod(2008) ///
    lags(1984 1989 1994 1999 2002 2005) maxyear(2017) stub(pl08_trunc)

********************************************************************************
* 10-11.  Pakistan treated in 2014.  India is dropped from the donor pool: under
*         the paper's own claim India is treated after 2014 and cannot serve as a
*         clean donor.
*
*         The post uses the 53-country pool rather than the authors' 14.  Their
*         pool was assembled to bracket India, and it fits Pakistan at a
*         pre-treatment RMSPE of about 216 against India's 60 -- a gap from a
*         model that never tracked the treated unit is not evidence of anything.
*         On the 53-country pool Pakistan fits at about 71, comparable to India's
*         own fit, so the comparison is between two models that both fit.  Both
*         runs are kept and 10_numbers.do reports both fits.
********************************************************************************
run_sc, panel(p53) outcome(rgdppc_e) triso(PAK) trperiod(2014) ///
    lags(`LAGS14') dropiso(IND) stub(pak53_e)
run_sc, panel(p14) outcome(rgdppc_e) triso(PAK) trperiod(2014) ///
    lags(`LAGS14') dropiso(IND) stub(pak14_e)

********************************************************************************
* 12.  Storage precision.  Identical to run 1 except that the outcome is recast
*      to Stata `float' before estimation, which is how the authors' shipped
*      panel stores it.
********************************************************************************
run_sc, panel(p14) outcome(rgdppc_e) triso(IND) trperiod(2014) ///
    lags(`LAGS14') float stub(flt14_e)

********************************************************************************
* 13.  The authors' own panel, the authors' own command, verbatim.  This is the
*      number their replication package produces.
********************************************************************************
use "$raw/income_panel.dta", clear
replace iso3code = strtrim(iso3code)
gen byte donor_core = inlist(iso3code,"CHN","IDN","BGD","PAK","VNM") ///
                    | inlist(iso3code,"THA","PHL","EGY","BRA","MEX") ///
                    | inlist(iso3code,"TUR","ETH","ZAF","MYS")
keep if iso3code == "IND" | donor_core == 1
keep if year > 1983
egen id = group(iso3code)
tsset id year

preserve
    keep id iso3code
    duplicates drop
    save "$gaps/xw_aut14_e.dta", replace
restore

quietly levelsof id if iso3code == "IND", local(tr)
display as text _n "{hline 78}"
display as text "RUN aut14_e: the authors' shipped panel, their exact command"
display as text "{hline 78}"
synth rgdppc rgdppc(1986) rgdppc(1991) rgdppc(1996)   ///
      rgdppc(2001) rgdppc(2006) rgdppc(2011)          ///
      csh_g hc csh_x csh_i,                           ///
      trunit(`tr') trperiod(2014) nested              ///
      keep("$gaps/aut14_e") replace

display as result _n "03_estimate.do complete"
