source("Z:/ek559/mining_wq/code/coal_mining_water_quality/k2_common.r"); options(width=200)
d <- build_k2_panel("main") %>% filter(!is.na(STATE_CODE)); d$hi <- as.integer(d$sulfur_mean0>=1.5)
keep <- c("PWSID","VIOLATION_ID","NON_COMPL_PER_BEGIN_DATE","NON_COMPL_PER_END_DATE","CONTAMINANT_CODE","VIOL_FIRST_REPORTED_DATE","VIOLATION_CATEGORY_CODE_MR","nitrates","arsenic","inorganic_chemicals")
v <- as.data.frame(data.table::fread(file.path(ROOT,"clean_data/cws_data/violation.csv"),select=keep,colClasses="character"))
v <- v[v$PWSID %in% d$PWSID & v$VIOLATION_CATEGORY_CODE_MR=="1",]
v$b<-as.Date(v$NON_COMPL_PER_BEGIN_DATE); v$e<-as.Date(v$NON_COMPL_PER_END_DATE)
cat("cols:",grep("SOURCE|source|gw|OWNER|POP",names(d),value=TRUE),"\n")
cat("\n== IOC-family MR records covering 88-91 in PA by contaminant/dates\n")
a<-v%>%filter(inorganic_chemicals=="1"|arsenic=="1"|nitrates=="1",substr(PWSID,1,2)=="PA",b<=as.Date("1991-12-31"),e>=as.Date("1988-01-01"))%>%distinct(PWSID,VIOLATION_ID,CONTAMINANT_CODE,.keep_all=TRUE)
print(a%>%count(CONTAMINANT_CODE,b,e,first=substr(VIOL_FIRST_REPORTED_DATE,1,10))%>%arrange(desc(n))%>%head(25))
# new-violation coding: 100 only in the calendar year the period begins
for(k in c("nitrates","arsenic","inorganic_chemicals")){
  n<-v%>%filter(.data[[k]]=="1")%>%transmute(PWSID,year=as.integer(format(b,"%Y")))%>%distinct()%>%mutate(x=100)
  names(n)[3]<-paste0(k,"_new"); d<-left_join(d,n,by=c("PWSID","year")); d[[paste0(k,"_new")]][is.na(d[[paste0(k,"_new")]])]<-0 }
d$nitrates_len <- 100*d$nitrates_MR_share_days
d$preg <- ifelse(d$STATE_CODE=="PA",substr(d$PWSID,3,3),d$STATE_CODE); d$sreg<-paste(d$STATE_CODE,d$preg)
cat("\nPA regions x hi (utilities)\n"); print(table(distinct(filter(d,STATE_CODE=="PA"),PWSID,preg,hi)[,c("preg","hi")]))
g<-function(x,l,ocs,fe="PWSID+STATE_CODE^year"){for(oc in ocs){m<-feols(as.formula(paste(oc,"~num_facilities|",fe,"|num_coal_mines_linked_sum~post95:sulfur_mean0")),x,cluster=~PWSID,notes=FALSE);k<-coeftable(m)[1,];cat(sprintf("%-34s %-28s %.2f (%.2f) p=%.2f F=%.1f N=%d mean=%.2f\n",l,oc,k[1],k[2],k[4],fitstat(m,"ivwald")[[1]]$stat,nobs(m),mean(x[[oc]])))}}
bin<-c("nitrates_MR_bin","arsenic_MR_bin","inorganic_chemicals_MR_bin"); new<-c("nitrates_new","arsenic_new","inorganic_chemicals_new")
cat("\n== 2SLS\n"); g(d,"main",bin); g(d,"new violations begun",new); d9<-filter(d,!year%in%1988:1991); g(d9,"new, no 88-91",new)
g(d,"share-of-year (nitr)",c("nitrates_MR_share_days"))
g(d,"PA region x year FE",bin,"PWSID+sreg^year"); g(d,"PA region x yr FE, new",new,"PWSID+sreg^year")
cat("\n== new violations begun per 100 util by yr (nitrates), PA\n"); print(as.data.frame(d%>%filter(STATE_CODE=="PA",year<=1996)%>%group_by(year,hi)%>%summarise(new=round(mean(nitrates_new),1),act=round(mean(nitrates_MR_bin),1),.groups="drop")%>%tidyr::pivot_wider(names_from=hi,values_from=c(new,act))))
