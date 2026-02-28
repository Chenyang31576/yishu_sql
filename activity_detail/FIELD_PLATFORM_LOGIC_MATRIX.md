## O2O活動明細字段×平台矩陣

閱讀指引：平台簡寫 MT券/MT無券/ELM/DMALL/TXD/JDDJ。通用規則放左列，差異在右列按平台標註，避免超寬表。

### 平台與來源
| 平台 | 數據源 | 篩選 |
|---|---|---|
| MT券 | dwd_mt_activity_detail_info_d | coupon_group LIKE '%券%' |
| MT無券 | dwd_mt_activity_detail_info_d | coupon_group NOT LIKE '%券%' |
| ELM | dwd_ele_activity_detail_info_d | — |
| DMALL | dwd_dmall_activity_detail_info_d | — |
| TXD | dwd_txd_activity_detail_info_d | 部分品牌轉ELM |
| JDDJ | dwd_jddj_activity_detail_info_d | — |

### 基礎/時間/訂單
| 字段 | 通用 | 平台特例 |
|---|---|---|
| brand | 全平台 brand_partner | — |
| platform | 寫死平台名 | TXD: 按品牌/日期改為 ELM |
| order_month | 多數 NULL | DMALL/TXD/JDDJ: 有值 |
| ds | 日分區 | — |
| order_date | 訂單日期 | ELM: bill_date；其餘 date/order_date |
| order_id | 主訂單ID | MT: order_number_sha256；ELM: order_number；TXD: main_order_number |
| order_create_time | 下單時間 | DMALL/JDDJ: order_create_time；其餘 order_time |
| order_finish_time | 完成/結算時間 | MT: settlement_time；ELM/TXD: biz_time；DMALL/JDDJ: order_finish_time |
| order_type | 訂單類型 | MT: settlement_type；ELM: order_type；TXD: order_type；DMALL/JDDJ: NULL |

### 活動/券字段
| 字段 | 通用 | 平台特例 |
|---|---|---|
| activity_type | 活動/券類型 | MT: coupon_name；DMALL: coupon_type2；TXD: activity_type_name；JDDJ: subsidy_type |
| activity_name | 活動名稱 | MT: COALESCE(activity_attribution,'-')；DMALL: coupon_batch_name；TXD: activity_name；JDDJ: session_name |
| coupon_group | 活動組/券組 | MT: COALESCE(sheet_name,'为空')；ELM: activity_type；TXD: activity_type_name；JDDJ: subsidy_type |
| coupon_name | 滿減/券名 | MT券: 百事特例，券→滿減，非券→coupon_group；MT無券: 源coupon_name；ELM/TXD: 科赴維表滿減，非科赴正則滿減；DMALL: coupon_batch_desc；JDDJ: subsidy_name |
| coupon_threshold | 券門檻 | MT: 源coupon_threshold；ELM/TXD: 科赴維表，非科赴正則；DMALL: REGEXP_EXTRACT滿/減/現金/無門檻；JDDJ: subsidy_threshold |
| coupon_face_value | 券面額 | MT: 源coupon_amount；ELM/TXD: 科赴維表，非科赴正則；DMALL: REGEXP_EXTRACT滿/減/現金額；JDDJ: subsidy_level |
| coupon_discount | 折扣率 | MT: 科赴 amount/thres；非科赴 1-amount/thres，防除零；ELM/TXD: 科赴門檻分支，非科赴正則或費用/GMV；DMALL/JDDJ: 科赴 amount/thres，非科赴 1-amount/thres，防除零 |
| coupon_type | 券分類 | MT: 百事特例，02層按折扣重算；ELM: 品牌映射(科赴/可口可樂/其他)；DMALL: 科赴麥德龍/西格蕾→co-invest，聯合/現金→coupon-joint，else coupon-brand；TXD: 科赴聯合/三方混補/運/商品券，非科赴運費/買贈/混補等；JDDJ: 品牌映射(科赴/可口可樂/太太樂/其他) |

### 門店/渠道
| 字段 | 通用 | 平台特例 |
|---|---|---|
| channel_name | 門店/渠道名 | MT: retailer_name；ELM: 空則正則去括號；DMALL: channel_name；TXD: company_name；JDDJ: t2.shop_name 維表 |
| store_name | 展示門店名 | MT/ELM/DMALL/TXD: store_name；JDDJ: t3.store_name |
| province | 省 | MT/TXD/ELM: province；DMALL/JDDJ: NULL |
| city | 市 | 全平台 city，有值則保留 |

### 商品
| 字段 | 通用 | 平台特例 |
|---|---|---|
| upc_code | 商品碼 | MT/ELM: upc_code；DMALL/TXD/JDDJ: bar_code |
| collect_product_name | 標準商品名 | MT/DMALL/JDDJ: sku_name；ELM/TXD: NULL |

### 金額/數量
| 字段 | 通用 | 平台特例 |
|---|---|---|
| price | 售價/原價 | MT: 2025-06-01前 original_price，後 original_price/discounted_sales_num；其他直接 price/original_price |
| sales_volume | 量口徑 | MT: 核心品牌→discounted_sales_num，通用磨坊等→sales_order_num；ELM/DMALL/TXD: sales_num；JDDJ: subsidy_num |
| discounted_sales_num | 折後件數 | MT: 有值；其他平台 0 |
| sales_order_num | 訂單數 | MT: 有值；其他平台 0 |
| activity_gmv | 活動GMV | MT: 見下方公式；ELM/TXD: original_amount；DMALL: original_price；JDDJ: gov |
| activity_expense | 補貼費用 | MT/ELM/TXD: subsidy_amount；DMALL: brand_bear_amount；JDDJ: brand_fee |

### 費用/維度
| 字段 | 通用 | 平台特例 |
|---|---|---|
| expense_party | 費用方 | MT: 2024-01-01~2025-01-31用源，其他日期用維表；其他平台 NULL/維表 |
| expense_group | 費用分組 | 同上 | — |
| coupon_name_non_coupon | 無券活動名 | MT無券: 維表 activity_type；其他平台 NULL |
| activity_attribution | 活動歸屬 | MT: COALESCE(activity_attribution,'-')；其他 NULL |
| settlement_entity | 結算實體 | MT 有值；其他 NULL |
| create_coupon_type | 創建方式 | MT 有值；其他 NULL |
| campaign_name | 投放活動名 | MT 有值；其他 NULL |
| brand_bear_pct | 品牌承擔占比 | JDDJ 有值；其他 NULL |

### 美團 activity_gmv 規則（保留原邏輯）
```sql
CASE 
  WHEN date < '2025-06-01' THEN CASE
    WHEN settlement_type='逆向' AND brand_partner IN (核心5品牌) THEN original_price*-1*discounted_sales_num
    WHEN settlement_type='正向' AND brand_partner IN (核心5品牌) THEN original_price*discounted_sales_num
    WHEN settlement_type='逆向' AND brand_partner IN (通用磨坊等+聖農) THEN original_price*-1*sales_order_num
    WHEN settlement_type='正向' AND brand_partner IN (通用磨坊等+聖農) THEN original_price*sales_order_num
    WHEN settlement_type='逆向' THEN original_price*-1*sales_order_num
    WHEN settlement_type='正向' THEN original_price*sales_order_num
    ELSE 0 END
  WHEN date >= '2025-06-01' THEN CASE
    WHEN settlement_type='逆向' THEN original_price*-1
    WHEN settlement_type='正向' THEN original_price
    ELSE original_price END
  ELSE original_price END
```

### 02層主要後處理（精簡）
- activity_gmv: DMALL科赴且rsp>0 → sales_volume*rsp；else activity_gmv
- activity_expense_with_tax: activity_expense*1.06
- coupon_discount_rate: 科赴20檔；非科赴5檔
- gts_activity_gmv: 科赴→product_gts*sales_volume；其他→activity_gmv*gts_coefficient
- 去重: JDDJ不去重；其他平台按平台+日期+訂單+城市+門店+upc+gmv取最大一條
- is_dirty_data: collect_product_name 是否包含 mt_sub_brand
- is_sdc: 匹配 dim_t_datatable_sdc_vender_type
- brand_filter_condition: 科赴特定UPC置NULL
