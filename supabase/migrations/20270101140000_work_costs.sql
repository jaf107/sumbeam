-- A cost the office pays back, and the office's payment (T12). Neither counts as spending or income.

alter domain public.entry_label drop constraint entry_label_check;
alter domain public.entry_label add constraint entry_label_check check (value in (
  'salary', 'side_income', 'gift', 'insurance', 'scholarship', 'interest', 'halal_profit', 'other',
  'lent', 'borrowed', 'interest_given', 'interest_charged', 'yearly_fee', 'other_fee',
  'share_paid_back', 'work'));
