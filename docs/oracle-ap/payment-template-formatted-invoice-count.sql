-- =============================================================================
-- Oracle EBS R12 Payables / Payments (IBY)
-- Count of invoices selected on a PPR (from a payment template) that are
-- already FORMATTED.
--
-- Output columns:
--   TEMPLATE_NAME
--   PPP                 (Payment Process Profile)
--   PAY_GROUP           (pay group(s) defined on the template)
--   FORMATTED_INVOICE_COUNT
-- =============================================================================

-- -----------------------------------------------------------------------------
-- Query 1 (summary): template name, PPP, pay group(s), formatted invoice count
-- -----------------------------------------------------------------------------
SELECT apt.template_name,
       NVL(ippt.system_profile_name, '<<none on template>>') AS ppp,
       CASE
         WHEN apt.pay_group_option = 'ALL'
           THEN 'ALL'
         ELSE NVL(
                (SELECT LISTAGG(apg.vendor_pay_group, ', ')
                          WITHIN GROUP (ORDER BY apg.vendor_pay_group)
                   FROM ap_pay_group apg
                  WHERE apg.template_id = apt.template_id
                    AND apg.checkrun_id IS NULL),
                apt.pay_group_option
              )
       END AS pay_group,
       COUNT(DISTINCT asi.invoice_id || '-' || asi.payment_num)
         AS formatted_invoice_count
  FROM ap_payment_templates            apt
  LEFT JOIN iby_acct_pmt_profiles_tl   ippt
         ON ippt.payment_profile_id = apt.payment_profile_id
        AND ippt.language           = USERENV('LANG')
  JOIN ap_inv_selection_criteria_all   aisc
         ON aisc.template_id = apt.template_id
  JOIN ap_selected_invoices_all        asi
         ON asi.checkrun_id = aisc.checkrun_id
  JOIN iby_pay_service_requests        ipsr
         ON ipsr.call_app_pay_service_req_code = aisc.checkrun_name
        AND ipsr.calling_app_id                = 200   -- Payables
  JOIN iby_docs_payable_all            idp
         ON idp.payment_service_request_id = ipsr.payment_service_request_id
        AND idp.calling_app_id             = 200
        AND idp.calling_app_doc_unique_ref2 = TO_CHAR(asi.invoice_id)
  JOIN iby_payments_all                ipa
         ON ipa.payment_id = NVL(idp.formatting_payment_id, idp.payment_id)
 WHERE ipa.payment_status = 'FORMATTED'
   -- Optional filters:
   -- AND apt.template_name = :template_name
   -- AND aisc.creation_date >= TRUNC(SYSDATE) - 30
 GROUP BY apt.template_id,
          apt.template_name,
          apt.pay_group_option,
          ippt.system_profile_name
 ORDER BY apt.template_name;

-- -----------------------------------------------------------------------------
-- Query 2 (detail): same scope, one row per selected formatted invoice
-- -----------------------------------------------------------------------------
/*
SELECT apt.template_name,
       NVL(ippt.system_profile_name, '<<none on template>>') AS ppp,
       CASE
         WHEN apt.pay_group_option = 'ALL'
           THEN 'ALL'
         ELSE NVL(
                (SELECT LISTAGG(apg.vendor_pay_group, ', ')
                          WITHIN GROUP (ORDER BY apg.vendor_pay_group)
                   FROM ap_pay_group apg
                  WHERE apg.template_id = apt.template_id
                    AND apg.checkrun_id IS NULL),
                apt.pay_group_option
              )
       END AS pay_group,
       aisc.checkrun_name              AS ppr_name,
       aisc.status                     AS ppr_status,
       asi.invoice_id,
       asi.invoice_num,
       asi.payment_num,
       asi.vendor_name,
       asi.amount_remaining,
       ipa.payment_id,
       ipa.payment_status,
       ipa.payment_amount
  FROM ap_payment_templates            apt
  LEFT JOIN iby_acct_pmt_profiles_tl   ippt
         ON ippt.payment_profile_id = apt.payment_profile_id
        AND ippt.language           = USERENV('LANG')
  JOIN ap_inv_selection_criteria_all   aisc
         ON aisc.template_id = apt.template_id
  JOIN ap_selected_invoices_all        asi
         ON asi.checkrun_id = aisc.checkrun_id
  JOIN iby_pay_service_requests        ipsr
         ON ipsr.call_app_pay_service_req_code = aisc.checkrun_name
        AND ipsr.calling_app_id                = 200
  JOIN iby_docs_payable_all            idp
         ON idp.payment_service_request_id = ipsr.payment_service_request_id
        AND idp.calling_app_id             = 200
        AND idp.calling_app_doc_unique_ref2 = TO_CHAR(asi.invoice_id)
  JOIN iby_payments_all                ipa
         ON ipa.payment_id = NVL(idp.formatting_payment_id, idp.payment_id)
 WHERE ipa.payment_status = 'FORMATTED'
 ORDER BY apt.template_name, aisc.checkrun_name, asi.invoice_num;
*/

-- -----------------------------------------------------------------------------
-- Query 3 (template setup only): name, PPP, pay group — no invoice counts
-- Use when you only need what is configured on the template.
-- -----------------------------------------------------------------------------
/*
SELECT apt.template_name,
       NVL(ippt.system_profile_name, '<<none on template>>') AS ppp,
       CASE
         WHEN apt.pay_group_option = 'ALL'
           THEN 'ALL'
         ELSE NVL(
                (SELECT LISTAGG(apg.vendor_pay_group, ', ')
                          WITHIN GROUP (ORDER BY apg.vendor_pay_group)
                   FROM ap_pay_group apg
                  WHERE apg.template_id = apt.template_id
                    AND apg.checkrun_id IS NULL),
                apt.pay_group_option
              )
       END AS pay_group
  FROM ap_payment_templates          apt
  LEFT JOIN iby_acct_pmt_profiles_tl ippt
         ON ippt.payment_profile_id = apt.payment_profile_id
        AND ippt.language           = USERENV('LANG')
 ORDER BY apt.template_name;
*/
