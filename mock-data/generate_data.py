import random, hashlib
from datetime import datetime, timedelta

random.seed(42)

SURNAMES = '王李张刘陈杨赵黄周吴徐孙朱马胡郭林何高梁'
NAMES = '伟芳娜敏静丽强磊洋勇艳杰娟涛明超秀霞平刚'
EDUCS = ['高中','大专','本科','硕士','博士']
PROVS = [('广东','深圳'),('广东','广州'),('北京','北京'),('上海','上海'),('浙江','杭州'),('江苏','南京'),('四川','成都'),('湖南','长沙')]
PURPOSES = ['消费','经营','教育','装修','医疗']
CHANNELS = ['APP','H5','MINI_PROG','OFFLINE']
REJECTS = ['征信评分不足','负债率过高','收入不达标','多头借贷','近期逾期记录']

def rd(s,e):
    d=int((e-s).total_seconds())
    return s+timedelta(seconds=random.randint(0,d))

def rphone():
    return '1'+str(random.choice([35,36,37,38,50,51,52,55,58,80,82,86,88]))+\
        ''.join([str(random.randint(0,9)) for _ in range(8)])

S=datetime(2023,1,1); E=datetime(2025,5,31)
sqls=[]

# users
sqls.append("INSERT INTO user_info(user_name,id_card,phone,gender,age,education,marital_status,province,city,occupation,annual_income,register_time) VALUES")
vals=[]
for i in range(1,501):
    g=random.choice([1,2]); a=random.randint(22,55)
    edu=random.choice(EDUCS); p,c=random.choice(PROVS)
    inc=round(random.uniform(3,50),2)
    rt=rd(S-timedelta(days=365),E-timedelta(days=180))
    n=random.choice(SURNAMES)+random.choice(NAMES)+random.choice(NAMES)
    idc=''.join([str(random.randint(0,9)) for _ in range(18)])
    vals.append(f"('{n}','{idc}','{rphone()}',{g},{a},'{edu}','{random.choice(['未婚','已婚','离异'])}','{p}','{c}','{random.choice(['职员','个体','公务员','工程师','销售'])}',{inc},'{rt.strftime('%Y-%m-%d %H:%M:%S')}')")
sqls.append(',\n'.join(vals)+';')

# applications + approvals + disbursements + schedules
sqls.append("INSERT INTO loan_application(user_id,apply_amount,apply_term,loan_purpose,channel,apply_time,status) VALUES")
app_vals=[]
apr_vals=[]
dis_vals=[]
sch_vals=[]
txn_vals=[]
cno=0

for i in range(1,2001):
    uid=random.randint(1,500)
    amt=round(random.uniform(1000,200000),2)
    term=random.choice([3,6,9,12,18,24,36])
    at=rd(S,E)
    approved=random.random()<0.6
    st='APPROVED' if approved else 'REJECTED'
    app_vals.append(f"({uid},{amt},{term},'{random.choice(PURPOSES)}','{random.choice(CHANNELS)}','{at.strftime('%Y-%m-%d %H:%M:%S')}','{st}')")

    apt=at+timedelta(minutes=random.randint(5,1440))
    if approved:
        aa=round(amt*random.uniform(0.6,1.0),2)
        rate=round(random.uniform(0.045,0.18),4)
        rl=random.choice(['A','B','C','D'])
        apr_vals.append(f"({i},{uid},'APPROVED',{aa},{term},{rate},NULL,'{rl}','{apt.strftime('%Y-%m-%d %H:%M:%S')}',{random.choice([0,0,0,101,102])})")

        if random.random()<0.9:
            cno+=1
            cn=f"CL{at.strftime('%Y%m')}{cno:06d}"
            dt=apt+timedelta(hours=random.randint(1,48))
            dis_vals.append(f"({i},{uid},'{cn}',{aa},'{dt.strftime('%Y-%m-%d %H:%M:%S')}','622{random.randint(1000000000,9999999999)}',{term},{rate},'{random.choice(['EQUAL_INSTALLMENT','EQUAL_PRINCIPAL'])}','NORMAL')")

            mr=rate/12; mp=aa*mr*(1+mr)**term/((1+mr)**term-1) if mr>0 else aa/term
            rem=aa; overdue_loan=random.random()<0.15; os_period=random.randint(1,term) if overdue_loan else term+1
            for p in range(1,term+1):
                dd=(dt+timedelta(days=30*p)).strftime('%Y-%m-%d')
                di_=round(rem*mr,2); dp_=round(mp-di_,2)
                if p==term: dp_=round(rem,2)
                dt_=round(dp_+di_,2); rem=max(rem-dp_,0)
                ddt=datetime.strptime(dd,'%Y-%m-%d')
                if ddt>E:
                    ss='PENDING'; apt2='NULL'; apa='NULL'; od=0
                elif p>=os_period and overdue_loan:
                    od=random.randint(1,120)
                    if od<=60 and random.random()<0.5:
                        ss='PAID'; apt2=f"'{(ddt+timedelta(days=od)).strftime('%Y-%m-%d %H:%M:%S')}'"; apa=str(dt_)
                    else:
                        ss='OVERDUE'; apt2='NULL'; apa='NULL'
                else:
                    ss='PAID'; apt2=f"'{(ddt-timedelta(days=random.randint(0,3))).strftime('%Y-%m-%d %H:%M:%S')}'"; apa=str(dt_); od=0
                sch_vals.append(f"('{cn}',{uid},{p},'{dd}',{dp_},{di_},{dt_},{apt2},{apa},'{ss}',{od})")
    else:
        apr_vals.append(f"({i},{uid},'REJECTED',NULL,NULL,NULL,'{random.choice(REJECTS)}','{random.choice(['D','E'])}','{apt.strftime('%Y-%m-%d %H:%M:%S')}',0)")

sqls.append(',\n'.join(app_vals)+';')

sqls.append("INSERT INTO approval_record(apply_id,user_id,approval_result,approved_amount,approved_term,interest_rate,reject_reason,risk_level,approval_time,operator_id) VALUES")
sqls.append(',\n'.join(apr_vals)+';')

sqls.append("INSERT INTO loan_disbursement(apply_id,user_id,contract_no,disbursement_amount,disbursement_time,bank_card,loan_term,interest_rate,repay_method,status) VALUES")
sqls.append(',\n'.join(dis_vals)+';')

# split schedules into batches of 1000
for j in range(0,len(sch_vals),1000):
    batch=sch_vals[j:j+1000]
    sqls.append("INSERT INTO repayment_schedule(contract_no,user_id,period,due_date,due_principal,due_interest,due_total,actual_pay_time,actual_pay_amount,status,overdue_days) VALUES")
    sqls.append(',\n'.join(batch)+';')

# transactions
for _ in range(5000):
    uid=random.randint(1,500)
    ta=round(random.uniform(100,300000) if random.random()<0.1 else random.uniform(100,30000),2)
    tt=rd(S,E)
    txn_vals.append(f"({uid},NULL,'{random.choice(['REPAY','WITHDRAW','TRANSFER'])}',{ta},'{tt.strftime('%Y-%m-%d %H:%M:%S')}','{random.choice(['APP','BANK','AUTO_DEDUCT'])}','{random.choices(['SUCCESS','FAILED','PENDING'],weights=[90,7,3])[0]}','{hashlib.md5(str(random.random()).encode()).hexdigest()[:16]}','{random.randint(10,192)}.{random.randint(0,255)}.{random.randint(0,255)}.{random.randint(1,254)}')")

sqls.append("INSERT INTO transaction_flow(user_id,contract_no,txn_type,txn_amount,txn_time,txn_channel,txn_status,device_id,ip_address) VALUES")
sqls.append(',\n'.join(txn_vals)+';')

with open('/root/bigdata-docker/mock_data.sql','w') as f:
    f.write('USE credit_biz;\n')
    for s in sqls:
        f.write(s+'\n')
    f.write("SELECT 'ALL DATA LOADED' AS result;\n")
    f.write("SELECT 'user_info' AS tbl, COUNT(*) AS cnt FROM user_info UNION ALL SELECT 'loan_application', COUNT(*) FROM loan_application UNION ALL SELECT 'approval_record', COUNT(*) FROM approval_record UNION ALL SELECT 'loan_disbursement', COUNT(*) FROM loan_disbursement UNION ALL SELECT 'repayment_schedule', COUNT(*) FROM repayment_schedule UNION ALL SELECT 'transaction_flow', COUNT(*) FROM transaction_flow;\n")
print('SQL file generated')
