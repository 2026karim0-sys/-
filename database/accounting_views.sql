-- VIEWS FOR ACCOUNTING --

-- 1. Account Balances View
-- Calculates current balance for each account based on journal entries
create or replace view vw_account_balances as
select 
    a.id as account_id,
    a.company_id,
    a.code,
    a.name,
    a.name_en,
    a.account_type,
    a.normal_balance,
    coalesce(sum(jel.debit_amount), 0) as total_debit,
    coalesce(sum(jel.credit_amount), 0) as total_credit,
    case 
        when a.normal_balance = 'debit' then coalesce(sum(jel.debit_amount), 0) - coalesce(sum(jel.credit_amount), 0)
        else coalesce(sum(jel.credit_amount), 0) - coalesce(sum(jel.debit_amount), 0)
    end as current_balance,
    max(je.entry_date) as last_updated
from accounts a
left join journal_entry_lines jel on a.id = jel.account_id
left join journal_entries je on jel.journal_entry_id = je.id and je.status = 'posted'
where a.is_active = true
group by a.id, a.company_id, a.code, a.name, a.name_en, a.account_type, a.normal_balance;

-- 2. Trial Balance View
-- Flattens the hierarchy for reporting
create or replace view vw_trial_balance as
select 
    a.id as account_id,
    a.company_id,
    a.code,
    a.name,
    a.account_type,
    coalesce(sum(jel.debit_amount), 0) as debit_balance,
    coalesce(sum(jel.credit_amount), 0) as credit_balance
from accounts a
left join journal_entry_lines jel on a.id = jel.account_id
left join journal_entries je on jel.journal_entry_id = je.id and je.status = 'posted'
where a.is_active = true
group by a.id, a.company_id, a.code, a.name, a.account_type;
