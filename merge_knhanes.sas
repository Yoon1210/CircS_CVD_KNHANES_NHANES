options validvarname=v7;

%let source_dir=data/knhanes/raw;

%macro classify_syndrome(out, minimum, components);
    if sum(of &components)>=&minimum then &out=1;
    else if sum(sum(of &components),nmiss(of &components))<&minimum then &out=0;
    else &out=.;
%mend;

%macro prepare_cohort;
libname a "&source_dir" access=readonly;
data _null_;
    length directory $1024;
    directory=dcreate('prepared_cohort',pathname('work'));
    if missing(directory) then abort cancel;
run;
libname b "%sysfunc(pathname(work))/prepared_cohort";

%macro read_year(year);
    %local handle rc i variable available;
%let raw_variables=year sex age region ho_incm sm_presnt educ HE_wt HE_ht
        BD1 BD1_11 marri_1 marri_2 HE_wc HE_sbp HE_dbp DI1_dg DI1_2 HE_GLU HE_fst DE1_dg DE1_31 DE1_32
        HE_HDL_st2 HE_TG BP16_1 BP16_2 BP16_11 BP16_12 BP16_13 BP16_14 BP16_21 BP16_22 BP16_23 BP16_24
        BP_PHQ_1 BP_PHQ_2 BP_PHQ_3 BP_PHQ_4 BP_PHQ_5 BP_PHQ_6 BP_PHQ_7 BP_PHQ_8 BP_PHQ_9
        DI5_dg DI6_dg N_EN WT_ITVEX KSTRATA PSU;

    %let available=;
    %let handle=%sysfunc(open(a.hn&year._all,i));
    %if &handle=0 %then %do;
        %put ERROR: The KNHANES annual file HN&year._ALL could not be opened.;
        %abort cancel;
    %end;
    %do i=1 %to %sysfunc(countw(&raw_variables));
        %let variable=%scan(&raw_variables,&i);
        %if %sysfunc(varnum(&handle,&variable))>0 %then %let available=&available &variable;
    %end;
    %let rc=%sysfunc(close(&handle));

    data work.kn_&year;
        length psu $32;
        set a.hn&year._all(keep=&available);
    run;
    %if &syserr>4 %then %abort cancel;
%mend;

%read_year(14);
%read_year(16);
%read_year(18);
%read_year(20);
%read_year(24);

data b.allyear;
    set work.kn_14 work.kn_16 work.kn_18 work.kn_20 work.kn_24;
run;

data b.total;
    set b.allyear;
    if age<20 then delete;
    age_g=min(6,int((age-20)/10)+1);
    if year=2014 then do;
        if region in (1,2,3,4,5,6,7) then region_g=1;
        else if region in (8,9,10,11,12,13,14,15,16) then region_g=2;
    end;
    else do;
        if region in (1,2,3,4,5,6,7,8) then region_g=1;
        else if region in (9,10,11,12,13,14,15,16,17) then region_g=2;
    end;

    if ho_incm in (1,2) then incm_j=1;
    else if ho_incm in (3,4) then incm_j=2;
    if educ in (1,2,3,4,5) then educ_j=1;
    else if educ in (6,7,8) then educ_j=2;
    else educ_j=3;
    if marri_2=1 then marry=1;
    else if marri_1=2 or marri_2 in (2,3,4) then marry=0;
    if sm_presnt=1 then smoker_j=1;
    else if sm_presnt=0 then smoker_j=2;
    else smoker_j=3;
    if BD1_11 in (2,3,4,5,6) then drinking_j=1;
    else if BD1=1 or BD1_11 in (1,8) then drinking_j=2;
    else drinking_j=3;

    if HE_wt>0 and HE_ht>0 then do;
        BMI=HE_wt/(HE_ht/100)**2;
        if BMI<18.5 then obesity_j=1;
        else if BMI<23 then obesity_j=2;
        else if BMI<25 then obesity_j=3;
        else obesity_j=4;
    end;

    if HE_wc>0 then do;
        if sex=1 then ab_obesity=(HE_wc>=90);
        else if sex=2 then ab_obesity=(HE_wc>=85);
    end;
    if DI1_2 in (1,2,3,4) then bp_med=1;
    else if DI1_2=5 or (DI1_2=8 and DI1_dg=0) then bp_med=0;
    if HE_sbp>=130 or HE_dbp>=85 or bp_med=1 then high_bp=1;
    else if HE_sbp>0 and HE_dbp>0 and bp_med=0 then high_bp=0;
    if DE1_31=1 or DE1_32=1 then glu_med=1;
    else if DE1_dg=0 or (DE1_31=0 and DE1_32=0) then glu_med=0;
    if glu_med=1 or (HE_fst>=8 and HE_GLU>=100) then high_glu=1;
    else if HE_fst>=8 and HE_GLU>0 and glu_med=0 then high_glu=0;
    if HE_HDL_st2>0 then do;
        if sex=1 then low_hdl=(HE_HDL_st2<40);
        else if sex=2 then low_hdl=(HE_HDL_st2<50);
    end;
    if HE_TG>0 then high_tg=(HE_TG>=150);

    if year in (2014,2020) then do;
        if BP16_1>0 and BP16_1<=24 and BP16_2>0 and BP16_2<=24 then
            avg_sleep=(5*BP16_1+2*BP16_2)/7;
    end;
    else if 0<=min(BP16_11,BP16_13,BP16_21,BP16_23)
        and max(BP16_11,BP16_13,BP16_21,BP16_23)<=23
        and 0<=min(BP16_12,BP16_14,BP16_22,BP16_24)
        and max(BP16_12,BP16_14,BP16_22,BP16_24)<=59
        and nmiss(BP16_11,BP16_12,BP16_13,BP16_14,BP16_21,BP16_22,BP16_23,BP16_24)=0 then do;
        weekday_sleep=mod(1440+60*(BP16_13-BP16_11)+BP16_14-BP16_12,1440)/60;
        weekend_sleep=mod(1440+60*(BP16_23-BP16_21)+BP16_24-BP16_22,1440)/60;
        if min(weekday_sleep,weekend_sleep)>0 then avg_sleep=(5*weekday_sleep+2*weekend_sleep)/7;
    end;
    if avg_sleep>0 then short_sleep=(avg_sleep<6);

    array phq[9] BP_PHQ_1-BP_PHQ_9;
    do _i=1 to dim(phq);
        if phq[_i] not in (0,1,2,3) then phq[_i]=.;
    end;
    if n(of phq[*])=9 then depression=(sum(of phq[*])>=10);

    %classify_syndrome(mets,3,ab_obesity high_bp high_glu low_hdl high_tg);
    %classify_syndrome(circs,4,ab_obesity high_bp high_glu low_hdl high_tg short_sleep depression);
    if DI5_dg=1 or DI6_dg=1 then cvd=1;
    else if DI5_dg=0 and DI6_dg=0 then cvd=0;

    wt_total=wt_itvex/5;
    included=(nmiss(sex,age_g,incm_j,educ_j,marry,smoker_j,drinking_j,obesity_j,cvd,mets,circs)=0
              and wt_total>0 and cmiss(kstrata,psu)=0);
    drop _i weekday_sleep weekend_sleep;
run;

data b.ttotal;
    set b.total;
    if included=1;
run;

data work.kn_food_valid;
    set b.ttotal(keep=sex N_EN wt_total);
    if sex not in (1,2) then delete;
    if missing(N_EN) or N_EN<=0 then delete;
    if missing(wt_total) or wt_total<=0 then delete;
run;

proc sql;
    create table work.kn_food_totals as
    select sex,
           count(*) as n_valid,
           sum(wt_total) as total_weight
    from work.kn_food_valid
    group by sex;
quit;

proc sort data=work.kn_food_valid out=work.kn_food_sorted;
    by sex N_EN;
run;

proc sort data=work.kn_food_totals;
    by sex;
run;

data work.kn_food_median;
    merge work.kn_food_sorted(in=in_obs)
          work.kn_food_totals;
    by sex;
    retain cumulative_weight median_found;
    if first.sex then do;
        cumulative_weight=0;
        median_found=0;
    end;
    if in_obs then do;
        cumulative_weight+wt_total;
        if median_found=0 and cumulative_weight>=total_weight/2 then do;
            median_kcal=N_EN;
            output;
            median_found=1;
        end;
    end;
    keep sex median_kcal n_valid total_weight;
run;

proc sql noprint;
    select count(*) into :kn_food_median_count trimmed
    from work.kn_food_median
    where sex in (1,2) and not missing(median_kcal);
quit;

%macro assert_kn_food_median;
    %if &kn_food_median_count ne 2 %then %do;
        %put ERROR: KNHANES N_EN weighted medians are missing for one or both sexes.;
        %abort cancel;
    %end;
%mend;
%assert_kn_food_median;

data b.food_median;
    set work.kn_food_median;
run;

proc print data=b.food_median noobs;
    title 'KNHANES sex-specific weighted median of N_EN (kcal/day)';
run;
title;

proc sql;
    create table work.kn_food_final as
    select a.*,
           case when a.sex=1 and not missing(a.N_EN)
                     and a.N_EN>0 and not missing(b.median_kcal)
                then (a.N_EN>=b.median_kcal)
                else . end as food_male,
           case when a.sex=2 and not missing(a.N_EN)
                     and a.N_EN>0 and not missing(b.median_kcal)
                then (a.N_EN>=b.median_kcal)
                else . end as food_female
    from b.ttotal as a
    left join work.kn_food_median as b
       on a.sex=b.sex;
quit;

data b.ttotal;
    set work.kn_food_final;
    label food_male='Male total energy: sex-specific weighted N_EN median'
          food_female='Female total energy: sex-specific weighted N_EN median';
run;

proc freq data=b.ttotal;
    tables sex*food_male sex*food_female / missing;
run;

proc sql;
    select count(*) as final_n,
           min(age) as min_age,
           sum(case when missing(age) or age<20 then 1 else 0 end)
               as invalid_age_n,
           sum(case when sex=1 and not missing(food_female)
                    then 1 else 0 end) as invalid_female,
           sum(case when sex=2 and not missing(food_male)
                    then 1 else 0 end) as invalid_male,
           sum(case when sex=1 and missing(food_male)
                    then 1 else 0 end) as missing_food_male,
           sum(case when sex=2 and missing(food_female)
                    then 1 else 0 end) as missing_food_female
    from b.ttotal;
quit;

proc datasets library=work nolist;
delete kn_smd_base / memtype=view;
delete kn_smd_base / memtype=data;
quit;

%macro kn_check_source;
%if not %sysfunc(exist(b.total)) %then %do;
%put ERROR: Saved B.TOTAL was not found in the assigned library.;
%abort cancel;
%end;
%mend;
%kn_check_source;
%let kn_design_keep=;
proc sql noprint;
select name into :kn_design_keep separated by ' ' from dictionary.columns
where libname='B' and memname='TOTAL' and upcase(name) in ('KSTRATA','PSU');
quit;

data work.kn_smd_base(compress=yes);
    set b.total;
run;

%macro kn_compare_saved;
%local rebuilt saved;
%if %sysfunc(exist(b.ttotal)) %then %do;
proc sql noprint;
select sum(included) into :rebuilt trimmed from work.kn_smd_base;
select count(*) into :saved trimmed from b.ttotal;
quit;
%put NOTE: Reconstructed included N=&rebuilt.;
%put NOTE: Saved B.TTOTAL N=&saved.;
%if &rebuilt ne &saved %then %do;
%put ERROR: Included counts differ. Review saved file versions/selection before continuing.;
%abort cancel;
%end;
%end;
%mend;
%kn_compare_saved;

proc format;
value knsex 1='Men' 2='Women';
value knage 1='20-29' 2='30-39' 3='40-49' 4='50-59' 5='60-69' 6='70+';
value kninc 1='Q1-Q2' 2='Q3-Q4';
value knreg 1='Urban (original grouping)' 2='Rural (original grouping)';
value knedu 1='High school or less (original coding)'
2='College or above (original coding)' 3='Unknown';
value knsmk 1='Smoker (original coding)' 2='Non-smoker (original coding)' 3='Unknown';
value kndrk 1='Drinker (original coding)' 2='Non-drinker (original coding)' 3='Unknown';
value knbmi 1='Underweight (<18.5)' 2='Normal weight (18.5-<23)'
3='Overweight (23-<25)' 4='Obesity (>=25)';
value knmar 0='Never married' 1='Ever married';
value knyn 0='No' 1='Yes';
run;
data _null_;
length Characteristic $32 Category $100 Included Excluded 8;
if _n_=1 then do;
declare hash h();
h.defineKey('var_order','Characteristic','level','Category','is_missing');
h.defineData('var_order','Characteristic','level','Category','is_missing','Included','Excluded');
h.defineDone();
end;
set work.kn_smd_base(rename=(included=group_included)) end=last;
format sex knsex. age_g knage. region_g knreg. incm_j kninc. educ_j knedu. smoker_j knsmk. drinking_j kndrk. obesity_j knbmi. marry knmar. cvd depression ab_obesity high_bp high_glu low_hdl high_tg short_sleep mets circs knyn.;
array x[*] sex age_g region_g incm_j educ_j marry smoker_j drinking_j obesity_j cvd depression ab_obesity high_bp high_glu low_hdl high_tg short_sleep mets circs;
do var_order=1 to dim(x);
Characteristic=vname(x[var_order]); level=x[var_order]; is_missing=missing(level);
if is_missing then do; level=.; Category='Missing'; end;
else Category=strip(vvalue(x[var_order]));
if h.find() ne 0 then do; Included=0; Excluded=0; end;
Included=Included+(group_included=1); Excluded=Excluded+(group_included=0);
rc=h.replace();
end;
if last then rc=h.output(dataset:'work.kn_counts');
run;
proc sql noprint;
select sum(included=1),sum(included=0)
into :kn_n1 trimmed,:kn_n0 trimmed from work.kn_smd_base;
create table work.kn_den as
select var_order,
sum(case when is_missing=0 then Included else 0 end) as N1,
sum(case when is_missing=0 then Excluded else 0 end) as N0
from work.kn_counts group by var_order;
create table work.kn_calc as
select a.*,b.N1,b.N0 from work.kn_counts a
left join work.kn_den b on a.var_order=b.var_order
order by a.var_order,a.is_missing,a.level;
quit;
data b.kn_Table_S2;
set work.kn_calc;
SMD=.;
if is_missing=0 and N1>0 and N0>0 then do;
p1=Included/N1; p0=Excluded/N0;
denominator=sqrt((p1*(1-p1)+p0*(1-p0))/2);
if denominator>0 then SMD=abs(p1-p0)/denominator;
else if p1=p0 then SMD=0;
end;
keep var_order Characteristic Category Included Excluded SMD;
run;
title 'Table S2. KNHANES included versus excluded participants aged >=20';

proc report data=b.kn_Table_S2 nowd;
columns var_order Characteristic Category Included Excluded SMD;
define var_order / order order=internal noprint;
define Characteristic / order order=data;
define Category / display;
define Included / display "Included (n=&kn_n1)" format=comma12.;
define Excluded / display "Excluded (n=&kn_n0)" format=comma12.;
define SMD / display 'Absolute SMD' format=8.3;
run;
title;
proc sql;
create table b.kn_preprocess_audit as
select year,count(*) as n,
sum(missing(HE_wc) and not missing(ab_obesity)) as missing_waist_classified,
sum(missing(HE_HDL_st2) and not missing(low_hdl)) as missing_hdl_classified,
sum(missing(avg_sleep) and not missing(short_sleep)) as missing_sleep_classified,
sum(nmiss(ab_obesity,high_bp,high_glu,low_hdl,high_tg)>0
and not missing(mets)) as incomplete_mets_classified,
sum(nmiss(ab_obesity,high_bp,high_glu,low_hdl,high_tg,short_sleep,depression)>0
and not missing(circs)) as incomplete_circs_classified,
sum(included=1) as included_n
from work.kn_smd_base group by year;
quit;
proc print data=b.kn_preprocess_audit noobs; run;

%mend;

%prepare_cohort;

%let survey=KNHANES;
%let survey_strata=kstrata;
%let survey_psu=psu;
%let result_table=knhanes_results;
%let imputations=50;
%let imputation_seed=20261108;
%let mi_covariates=sex age_g incm_j educ_j marry smoker_j drinking_j obesity_j;
%let mi_covariates_sql=sex,age_g,incm_j,educ_j,marry,smoker_j,drinking_j,obesity_j;
%let male_code=1;
%let female_code=2;
%let age_reference=1;
%let energy=N_EN;
%let bmi_category=obesity_j;
%let model2_covariates=sex age_g incm_j educ_j marry smoker_j drinking_j;
%let model2_classes=sex(ref='1') age_g(ref='1') incm_j(ref='2') educ_j(ref='1')
    marry(ref='1') smoker_j(ref='2') drinking_j(ref='2');
%let subgroups=&model2_covariates &bmi_category energy_group;

data work.complete_cases;
    set b.ttotal(keep=year cvd mets circs BMI n_en wt_total
                      &survey_strata &survey_psu &mi_covariates);
    analysis_weight=wt_total;
    format year cvd mets circs &mi_covariates;
run;

data work.imputation_input(compress=yes);
    set b.total(keep=year cvd mets circs BMI n_en wt_total
                     &survey_strata &survey_psu &mi_covariates);
    if nmiss(cvd,mets,circs)>0 then delete;
    analysis_weight=wt_total;
    if analysis_weight<=0 or cmiss(&survey_strata,&survey_psu)>0 then delete;
    format year cvd mets circs &mi_covariates;
run;

%macro impute_covariates;
    %local i variable missing_count levels fcs;
    %let fcs=;

    %do i=1 %to %sysfunc(countw(&mi_covariates));
        %let variable=%scan(&mi_covariates,&i);
        proc sql noprint;
            select coalesce(sum(missing(&variable)),0), count(distinct &variable)
            into :missing_count trimmed, :levels trimmed
            from work.imputation_input;
        quit;
        %if &sqlrc ne 0 %then %abort cancel;

        %if &missing_count>0 %then %do;
            %if &levels<2 %then %do;
                %put ERROR: Too few observed levels to impute &variable..;
                %abort cancel;
            %end;
            %if &levels=2 %then
                %let fcs=&fcs logistic(&variable / link=logit likelihood=augment);
            %else
                %let fcs=&fcs logistic(&variable / link=glogit likelihood=augment);
        %end;
    %end;

    %if %length(%superq(fcs))=0 %then %do;
        %put ERROR: No covariates with missing values were found in the imputation sample.;
        %abort cancel;
    %end;

    proc mi data=work.imputation_input out=work.imputed(compress=yes)
            nimpute=&imputations seed=&imputation_seed;
        class year cvd mets circs &mi_covariates;
        fcs nbiter=30 &fcs;
        var year cvd mets circs &mi_covariates;
    run;
    %if &syserr>4 %then %abort cancel;
%mend;

%macro check_imputations;
    %local participants datasets invalid first last;
    proc sql noprint;
        select count(*) into :participants trimmed from work.imputation_input;
        create table work.imputation_audit as
        select _Imputation_, count(*) as participants,
               sum(nmiss(&mi_covariates_sql)>0) as missing_covariates,
               sum(analysis_weight>0 and cmiss(&survey_strata,&survey_psu)=0)
                   as weighted_participants
        from work.imputed
        group by _Imputation_;
        select count(*), coalesce(sum(participants ne &participants or missing_covariates>0),0),
               min(_Imputation_), max(_Imputation_)
        into :datasets trimmed, :invalid trimmed, :first trimmed, :last trimmed
        from work.imputation_audit;
    quit;
    %if &sqlrc ne 0 %then %abort cancel;
    %if &participants=0 or &datasets ne &imputations or &invalid>0
        or &first ne 1 or &last ne &imputations %then %do;
        %put ERROR: Imputed datasets did not pass the count and completeness checks.;
        %abort cancel;
    %end;
%mend;

%macro unavailable_model(mi=, model=, exposure=, reason=);
    data work.model_result;
        length Survey $8 Analysis $20 Exposure $24 Contrast $32 Model_Status $40;
        Survey="&survey";
        Exposure="&exposure";
        Model=&model;
        Imputations=0;
        Analysis='Complete case';
        %if &mi=1 %then %do;
            Imputations=&imputations;
            Analysis='Multiple imputation';
        %end;
        Model_Status="&reason";
        call missing(Estimate,StdErr,DF,WithinVariance,BetweenVariance,OR,LowerCI,UpperCI,P_value);
        %if &exposure=Four_groups %then %do;
            Contrast='CircS only'; output;
            Contrast='MetS only'; output;
            Contrast='Both'; output;
        %end;
        %else %do;
            Contrast="&exposure";
            output;
        %end;
    run;
    proc append base=work.&result_table data=work.model_result;
    run;
%mend;

%macro fit_model(data=, mi=, model=, exposure=, effects=, class=, terms=, restriction=);
    %local i effect expected nconv badconv groups invalid pool_count complete_df
           fit_status survey_fit_status group_count;
    %let expected=1;
    %if &mi=1 %then %let expected=&imputations;

    proc datasets library=work nolist nowarn;
        delete model_estimates model_convergence model_summary model_pool model_result;
    quit;

    ods exclude all;
    ods output Estimates=work.model_estimates ConvergenceStatus=work.model_convergence;
    proc surveylogistic data=&data varmethod=taylor order=internal;
        %if &mi=1 %then %do;
            by _Imputation_;
        %end;
        %if %length(%superq(restriction)) %then %do;
            where &restriction;
        %end;
        strata &survey_strata;
        cluster &survey_psu;
        weight analysis_weight;
        class &class / param=ref;
        model cvd(event='1') = &terms;
        %if &exposure=Four_groups %then %do;
            estimate 'CircS only' syndrome_group 1 0 0 / cl;
            estimate 'MetS only'  syndrome_group 0 1 0 / cl;
            estimate 'Both'       syndrome_group 0 0 1 / cl;
        %end;
        %else %do;
            %do i=1 %to %sysfunc(countw(&effects));
                %let effect=%scan(&effects,&i);
                estimate "&effect" &effect 1 / cl;
            %end;
        %end;
    run;
    %let fit_status=&syserr;
    %let survey_fit_status=&fit_status;
    ods output close;
    ods exclude none;

    %if &fit_status>4 or not %sysfunc(exist(work.model_estimates))
        or not %sysfunc(exist(work.model_convergence)) %then %do;
        %put WARNING: &survey model &model for &exposure did not produce estimates (MI=&mi).;
        %unavailable_model(mi=&mi,model=&model,exposure=&exposure,reason=Fit failed);
        %return;
    %end;

    proc sql noprint;
        select count(*), coalesce(sum(missing(Status) or Status ne 0),0)
        into :nconv trimmed, :badconv trimmed from work.model_convergence;
        create table work.model_summary as
        select Label, count(*) as Estimates_N,
               %if &mi=1 %then %do;
                   count(distinct _Imputation_) as Imputations_N,
               %end;
               %else %do;
                   1 as Imputations_N,
               %end;
               mean(Estimate) as Qbar, mean(StdErr**2) as Ubar,
               coalesce(var(Estimate),0) as B,
               min(DF) as SurveyDF,
               sum(nmiss(Estimate,StdErr,DF)>0 or StdErr<=0 or DF<=0) as Invalid_N
        from work.model_estimates
        group by Label
        order by Label;
        select count(*), coalesce(sum(Estimates_N ne &expected
                   or Imputations_N ne &expected or Invalid_N>0),0)
        into :groups trimmed, :invalid trimmed
        from work.model_summary;
    quit;
    %if &sqlrc ne 0 %then %abort cancel;
    %if &exposure=Four_groups %then %let group_count=3;
    %else %let group_count=%sysfunc(countw(&effects));

    %if &nconv ne &expected or &badconv>0 or &groups ne &group_count or &invalid>0 %then %do;
        %put WARNING: &survey model &model for &exposure had invalid or nonconverged fits (MI=&mi).;
        %unavailable_model(mi=&mi,model=&model,exposure=&exposure,reason=Fit invalid or nonconverged);
        %return;
    %end;

    %let pool_count=0;
    %if &mi=1 %then %do;
        proc sql noprint;
            create table work.model_to_pool as
            select e._Imputation_, e.Label, e.Estimate, e.StdErr
            from work.model_estimates as e
            inner join work.model_summary as s on e.Label=s.Label
            where s.B>1e-12*s.Ubar
            order by e.Label, e._Imputation_;
            select count(*), min(SurveyDF) format=best32.
            into :pool_count trimmed, :complete_df trimmed
            from work.model_summary where B>1e-12*Ubar;
        quit;
        %if &sqlrc ne 0 %then %abort cancel;

        %if &pool_count>0 %then %do;
            ods exclude all;
            ods output ParameterEstimates=work.model_pool;
            proc mianalyze data=work.model_to_pool edf=&complete_df;
                by Label;
                modeleffects Estimate;
                stderr StdErr;
            run;
            %let fit_status=&syserr;
            ods output close;
            ods exclude none;
            %if &fit_status>4 or not %sysfunc(exist(work.model_pool)) %then %do;
                %unavailable_model(mi=&mi,model=&model,exposure=&exposure,reason=Rubin pooling failed);
                %return;
            %end;
        %end;
    %end;

    data work.model_result;
        length Survey $8 Analysis $20 Exposure $24 Contrast $32 Model_Status $40;
        %if &pool_count>0 %then %do;
            merge work.model_summary work.model_pool;
            by Label;
        %end;
        %else %do;
            set work.model_summary;
            call missing(DF,Probt,LCLMean,UCLMean);
        %end;
        Survey="&survey";
        Model=&model;
        Exposure="&exposure";
        Contrast=Label;
        BetweenVariance=B;
        WithinVariance=Ubar;
        Imputations=0;
        Analysis='Complete case';
        %if &mi=1 %then %do;
            Imputations=&imputations;
            Analysis='Multiple imputation';
        %end;
        if Imputations=0 or B<=1e-12*Ubar then do;
            Estimate=Qbar;
            StdErr=sqrt(Ubar+(1+1/&expected)*B);
            DF=SurveyDF;
            LCLMean=Estimate-quantile('T',0.975,DF)*StdErr;
            UCLMean=Estimate+quantile('T',0.975,DF)*StdErr;
            Probt=2*probt(-abs(Estimate/StdErr),DF);
        end;
        OR=exp(Estimate);
        LowerCI=exp(LCLMean);
        UpperCI=exp(UCLMean);
        P_value=Probt;
        Model_Status='Estimated';
        %if &survey_fit_status=4 or &fit_status=4 %then %do;
            Model_Status='Estimated - review SAS warnings';
        %end;
        if nmiss(OR,LowerCI,UpperCI,P_value,DF)>0 then do;
            put 'WARNING: Inference is missing for ' Survey= Model= Exposure= Contrast=;
            Model_Status='Inference unavailable';
            call missing(OR,LowerCI,UpperCI,P_value);
        end;
        keep Survey Analysis Model Exposure Contrast Imputations Estimate StdErr DF
             WithinVariance BetweenVariance OR LowerCI UpperCI P_value Model_Status;
    run;
    %if &syserr>4 %then %abort cancel;

    proc append base=work.&result_table data=work.model_result;
    run;
    %if &syserr>4 %then %abort cancel;
%mend;

%impute_covariates;
%check_imputations;

proc sql noprint;
    select max(case when sex=&male_code then median_kcal else . end) format=best32.,
           max(case when sex=&female_code then median_kcal else . end) format=best32.
    into :male_cutoff trimmed, :female_cutoff trimmed
    from b.food_median;
quit;

data work.analysis_cases work.analysis_imputed(compress=yes);
    set work.complete_cases(in=complete) work.imputed;
    if analysis_weight<=0 or cmiss(&survey_strata,&survey_psu)>0 then delete;
    syndrome_group=circs+2*mets;
    if &energy>0 then do;
        if sex=&male_code and not missing(&male_cutoff) then energy_group=(&energy>=&male_cutoff);
        else if sex=&female_code and not missing(&female_cutoff) then energy_group=(&energy>=&female_cutoff);
    end;
    if complete then output work.analysis_cases;
    else output work.analysis_imputed;
run;

%macro fit_models(data=, mi=);
    %local model effect i classes covariates;
    %do model=0 %to 3;
        %let classes=;
        %let covariates=;
        %if &model=1 %then %do;
            %let classes=sex(ref="&male_code") age_g(ref="&age_reference");
            %let covariates=sex age_g;
        %end;
        %if &model>=2 %then %do;
            %let classes=&model2_classes;
            %let covariates=&model2_covariates;
        %end;
        %if &model=3 %then %do;
            %let classes=&classes energy_group(ref='0');
            %let covariates=&covariates energy_group;
        %end;

        %do i=1 %to 2;
            %let effect=%scan(circs mets,&i);
            %fit_model(data=&data, mi=&mi, model=&model, exposure=&effect, effects=&effect,
                       class=&effect(ref='0') &classes, terms=&effect &covariates);
        %end;
        %fit_model(data=&data, mi=&mi, model=&model, exposure=Four_groups,
                   class=syndrome_group(ref='0') &classes, terms=syndrome_group &covariates);
    %end;
%mend;

%macro fit_bmi_models;
    %local i effect;
    %do i=1 %to 2;
        %let effect=%scan(circs mets,&i);
        %fit_model(data=work.analysis_cases, mi=0, model=4, exposure=&effect, effects=&effect,
                   class=&effect(ref='0') &model2_classes &bmi_category(ref='2'),
                   terms=&effect &model2_covariates &bmi_category);
        %fit_model(data=work.analysis_cases, mi=0, model=5, exposure=&effect, effects=&effect,
                   class=&effect(ref='0') &model2_classes, terms=&effect &model2_covariates BMI);
    %end;
%mend;

%macro subgroup_models;
    %local i j k effect stratifier domain_var type_domain adjust variable;
    proc datasets library=work nolist nowarn;
        delete &survey._subgroups &survey._interactions;
    quit;

    %do i=1 %to 2;
        %let effect=%scan(circs mets,&i);
        %do j=1 %to %sysfunc(countw(&subgroups));
            %let stratifier=%scan(&subgroups,&j);
            %let domain_var=&stratifier;
            %let type_domain=;
            %if &stratifier=energy_group %then %do;
                %let domain_var=sex*energy_group;
                %let type_domain=sex;
            %end;

            %let adjust=;
            %do k=1 %to %sysfunc(countw(&model2_covariates));
                %let variable=%scan(&model2_covariates,&k);
                %if &variable ne &stratifier and (&stratifier ne energy_group or &variable ne sex) %then
                    %let adjust=&adjust &variable;
            %end;

            proc datasets library=work nolist nowarn;
                delete domain_estimates domain_status interaction_tests interaction_status;
            quit;
            ods exclude all;
            ods output Estimates=work.domain_estimates ConvergenceStatus=work.domain_status;
            proc surveylogistic data=work.analysis_cases varmethod=taylor nomcar;
                strata &survey_strata;
                cluster &survey_psu;
                weight analysis_weight;
                domain &domain_var;
                class &effect(ref='0') &adjust / param=ref;
                model cvd(event='1') = &effect &adjust;
                estimate 'Yes versus no' &effect 1 / cl;
            run;
            ods output close;

            ods output ModelANOVA=work.interaction_tests ConvergenceStatus=work.interaction_status;
            proc surveylogistic data=work.analysis_cases varmethod=taylor nomcar;
                strata &survey_strata;
                cluster &survey_psu;
                weight analysis_weight;
                %if %length(&type_domain) %then %do;
                    domain &type_domain;
                %end;
                class &effect(ref='0') &stratifier &adjust / param=ref;
                model cvd(event='1') = &effect|&stratifier &adjust;
            run;
            ods output close;
            ods exclude none;

            %if %sysfunc(exist(work.domain_status)) and %sysfunc(exist(work.domain_estimates)) %then %do;
                proc sort data=work.domain_status; by Domain; run;
                proc sort data=work.domain_estimates; by Domain; run;
                data work.subgroup_result;
                    length Exposure $8 Stratifier $20 Group $100;
                    merge work.domain_status(in=group_status) work.domain_estimates;
                    by Domain;
                    if not group_status or missing(Domain) then delete;
                    Exposure="&effect";
                    Stratifier="&stratifier";
                    Group=Domain;
                    if Status=0 and nmiss(Estimate,Lower,Upper,Probt)=0 then do;
                        OR=exp(Estimate);
                        LowerCI=exp(Lower);
                        UpperCI=exp(Upper);
                        P_value=Probt;
                    end;
                    keep Exposure Stratifier Group Status OR LowerCI UpperCI P_value;
                run;
                proc append base=work.&survey._subgroups data=work.subgroup_result; run;
            %end;

            %if %sysfunc(exist(work.interaction_tests)) and %sysfunc(exist(work.interaction_status)) %then %do;
                %if %length(&type_domain) %then %do;
                    proc sort data=work.interaction_tests; by Domain; run;
                    proc sort data=work.interaction_status; by Domain; run;
                %end;
                data work.interaction_result;
                    length Exposure $8 Stratifier $20 Group $100;
                    %if %length(&type_domain) %then %do;
                        merge work.interaction_tests(in=has_test) work.interaction_status(keep=Domain Status);
                        by Domain;
                        if not has_test then delete;
                    %end;
                    %else %do;
                        if _n_=1 then set work.interaction_status(keep=Status);
                        set work.interaction_tests;
                    %end;
                    if lowcase(compress(Effect)) not in ("&effect*&stratifier","&stratifier*&effect") then delete;
                    %if %length(&type_domain) %then %do;
                        if missing(Domain) then delete;
                        Group=Domain;
                    %end;
                    %else %do;
                        Group='All';
                    %end;
                    Exposure="&effect";
                    Stratifier="&stratifier";
                    if Status ne 0 then call missing(NumDF,DenDF,FValue,ProbF);
                    keep Exposure Stratifier Group Status NumDF DenDF FValue ProbF;
                run;
                proc append base=work.&survey._interactions data=work.interaction_result; run;
            %end;
        %end;
    %end;
%mend;

proc sort data=work.analysis_imputed;
    by _Imputation_;
run;

proc sql;
    create table work.sample_counts as
    select 'Complete case' as Analysis length=20, count(*) as Participants,
           sum(analysis_weight>0 and cmiss(&survey_strata,&survey_psu)=0)
               as Weighted_Participants
    from work.complete_cases
    union all
    select 'Multiple imputation', count(*),
           sum(analysis_weight>0 and cmiss(&survey_strata,&survey_psu)=0)
    from work.imputation_input;
quit;

title "&survey sample counts before model-specific exclusions";
proc print data=work.sample_counts noobs;
    format Participants Weighted_Participants comma10.;
run;
title;

proc datasets library=work nolist nowarn;
    delete &result_table;
quit;

%fit_models(data=work.analysis_cases, mi=0);
%fit_models(data=work.analysis_imputed, mi=1);
%fit_bmi_models;
%subgroup_models;

proc format;
    value model_label 0='Unadjusted' 1='Model 1' 2='Model 2' 3='Model 3'
                      4='Model 2 + categorical BMI' 5='Model 2 + continuous BMI';
run;

title "&survey associations with CVD";
proc print data=work.&result_table noobs;
    var Analysis Model Exposure Contrast OR LowerCI UpperCI P_value Model_Status;
    format Model model_label. OR LowerCI UpperCI 8.3 P_value pvalue8.4;
run;
title;

title "&survey subgroup models";
proc print data=work.&survey._subgroups noobs;
    format OR LowerCI UpperCI 8.3 P_value pvalue8.4;
run;
title "&survey Type III interaction tests";
proc print data=work.&survey._interactions noobs;
    format ProbF pvalue8.4;
run;
title;
