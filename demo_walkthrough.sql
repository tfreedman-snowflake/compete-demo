-- ============================================================================
-- DEMO WALKTHROUGH: AI_EXTRACT for Marketing Material Analysis
-- ============================================================================
-- Use this script during your customer demo for a clean, step-by-step flow
-- ============================================================================

-- PRE-DEMO: Run setup.sql first to create all objects

-- ============================================================================
-- STEP 1: SHOW THE STAGE AND UPLOADED IMAGES
-- ============================================================================

USE DATABASE OPERATIONS_DEMO;
USE SCHEMA PROMOTIONS;

-- Show the internal stage configuration
DESC STAGE promotional_images;

-- List the promotional images we'll be processing
LIST @promotional_images;

-- Preview directory metadata
SELECT * FROM DIRECTORY(@promotional_images);

-- ============================================================================
-- STEP 2: DEMONSTRATE AI_EXTRACT ON A SINGLE IMAGE (Interactive)
-- ============================================================================

-- Let's see AI_EXTRACT in action on ONE image first
-- This shows the raw power of the function before we run the full pipeline

SELECT 
    RELATIVE_PATH as filename,
    AI_EXTRACT(
        file => TO_FILE('@promotional_images', RELATIVE_PATH),
        responseFormat => {
            'dispensary_name': 'The name of the cannabis dispensary or company',
            'promotion_name': 'The name/title of the sale or promotion',
            'sale_start_date': 'Start date in YYYY-MM-DD format (assume 2025)',
            'sale_end_date': 'End date in YYYY-MM-DD format',
            'products': 'Array of products: product_name, category, discount_percentage, description',
            'website_url': 'Website URL shown on the material'
        }
    ) as extracted_data
FROM DIRECTORY(@promotional_images)
WHERE RELATIVE_PATH ILIKE '%.png'
LIMIT 1;

-- ============================================================================
-- STEP 3: RUN THE FULL EXTRACTION PIPELINE
-- ============================================================================

-- Process ALL images and flatten to structured table
CALL run_full_extraction_pipeline();

-- ============================================================================
-- STEP 4: EXPLORE THE EXTRACTED DATA
-- ============================================================================

-- 4a: View raw JSON extractions (what AI_EXTRACT returned)
SELECT 
    source_file,
    raw_extraction:response:dispensary_name::STRING as dispensary,
    raw_extraction:response:promotion_name::STRING as promotion,
    raw_extraction:error as error,
    raw_extraction:response as response_data
FROM promotional_extractions_raw;

-- 4b: View the flattened, analytics-ready table
SELECT 
    dispensary_name,
    promotion_name,
    product_name,
    product_category,
    discount_percentage,
    sale_start_date,
    sale_end_date,
    sitewide_discount_pct
FROM promotion_deals
WHERE discount_percentage is not null
ORDER BY dispensary_name, discount_percentage DESC;

-- ============================================================================
-- STEP 5: BUSINESS ANALYTICS & COMPETITIVE INTELLIGENCE
-- ============================================================================

-- 5a: Which dispensary has the best deals right now?
SELECT 
    dispensary_name,
    COUNT(*) as total_deals,
    ROUND(AVG(discount_percentage), 1) as avg_discount,
    MAX(discount_percentage) as best_discount
FROM promotion_deals
GROUP BY dispensary_name
ORDER BY avg_discount DESC;

-- 5b: Discount analysis by product category
SELECT 
    product_category,
    COUNT(*) as num_deals,
    ROUND(AVG(discount_percentage), 1) as avg_discount,
    LISTAGG(DISTINCT dispensary_name, ', ') as dispensaries_with_deals
FROM promotion_deals
WHERE product_category IS NOT NULL and product_category != ''
GROUP BY product_category
ORDER BY avg_discount DESC;

-- 5c: Active promotions calendar
SELECT * FROM v_promotion_calendar;

-- ============================================================================
-- STEP 6: SHOW THE VALUE - COMPLEX QUERIES NOW POSSIBLE
-- ============================================================================

-- Find overlapping promotions between competitors
SELECT 
    a.dispensary_name as dispensary_a,
    b.dispensary_name as dispensary_b,
    a.promotion_name as promo_a,
    b.promotion_name as promo_b,
    GREATEST(a.sale_start_date, b.sale_start_date) as overlap_start,
    LEAST(a.sale_end_date, b.sale_end_date) as overlap_end
FROM (SELECT DISTINCT dispensary_name, promotion_name, sale_start_date, sale_end_date FROM promotion_deals) a
JOIN (SELECT DISTINCT dispensary_name, promotion_name, sale_start_date, sale_end_date FROM promotion_deals) b
    ON a.dispensary_name < b.dispensary_name
    AND a.sale_start_date <= b.sale_end_date 
    AND a.sale_end_date >= b.sale_start_date;


