CREATE DATABASE IF NOT EXISTS retail_sales_db;

USE retail_sales_db;

/* =====================================================================
   STAGING TABLES STEP
   ===================================================================== */
 
-- Make sure no staging tables with these names exist in this database

DROP TABLE IF EXISTS staging_orders;
DROP TABLE IF EXISTS staging_customers;
DROP TABLE IF EXISTS staging_products;
DROP TABLE IF EXISTS staging_monthly_targets;

-- Now we create staging tables to load the raw csv files. Following proper ETL standards.
-- The correct formats for each variable in the table is kept as VARCHAR so that there are no 
-- errors when loading the data in case some data are in different formats like text and yet
-- we say numeric for a variable so that data would not load.

CREATE TABLE staging_orders (
    OrderID         VARCHAR(50),
    OrderDate       VARCHAR(50),   
    CustomerID      VARCHAR(50),
    ProductID       VARCHAR(50),
    Quantity        VARCHAR(50),
    UnitPrice       VARCHAR(50),  
    DiscountPct     VARCHAR(50),   
    ShippingCost    VARCHAR(50),  
    SalesChannel    VARCHAR(50),
    Province        VARCHAR(50),
    DeliveryDays    VARCHAR(50),
    PromisedDays    VARCHAR(50),
    OrderStatus     VARCHAR(50),
    CustomerRating  VARCHAR(50)
) CHARACTER SET utf8mb4;


CREATE TABLE staging_customers (
    CustomerID      VARCHAR(50),
    CustomerLabel   VARCHAR(100),
    Segment         VARCHAR(50),
    Province        VARCHAR(50),
    Region          VARCHAR(50),
    City            VARCHAR(50),
    JoinDate        VARCHAR(50)
) CHARACTER SET utf8mb4;


CREATE TABLE staging_products (
    ProductID       VARCHAR(50),
    Category        VARCHAR(50),
    Subcategory     VARCHAR(50),
    ProductName     VARCHAR(100),
    UnitCost        VARCHAR(50),   
    ListPrice       VARCHAR(50),   
    Supplier        VARCHAR(100)
) CHARACTER SET utf8mb4;


CREATE TABLE staging_monthly_targets (
    YearMonth                 VARCHAR(50),
    Category                  VARCHAR(50),
    RevenueTarget             VARCHAR(50),   
    ProfitMarginTargetPct     VARCHAR(50),   
    ReturnRateTargetPct       VARCHAR(50),
    OnTimeDeliveryTargetPct   VARCHAR(50)
) CHARACTER SET utf8mb4;

-- Now make sure the tables are created with the variables 
-- we want but they should be empty because we haven't loaded the data

SELECT * FROM staging_customers;
SELECT * FROM staging_products;
SELECT * FROM staging_monthly_targets;
SELECT * FROM staging_orders;

-- Next, import the four CSVs into the staging tables (see README for DBeaver steps).

 
/* =====================================================================
   TASK 1 - DATA PROFILING STEP
   ===================================================================== */

-- After the four CSVs are SUCCESSFULLY imported into the staging tables
-- Row counts is next step to check every row was successfully imported 

-- 1. Row counts for every source table.
SELECT 'staging_orders' AS TableName, COUNT(*) AS RowCnt FROM staging_orders
UNION ALL SELECT 'staging_customers',       COUNT(*) FROM staging_customers
UNION ALL SELECT 'staging_products',        COUNT(*) FROM staging_products
UNION ALL SELECT 'staging_monthly_targets', COUNT(*) FROM staging_monthly_targets;
 
 
-- 2a. Unique-key check on every key that is supposed to be unique.
SELECT 'staging_orders.OrderID' AS KeyField, COUNT(*) AS RowCnt,
       COUNT(DISTINCT OrderID) AS DistinctKeys,
       COUNT(*) - COUNT(DISTINCT OrderID) AS Surplus
FROM staging_orders
UNION ALL SELECT 'staging_customers.CustomerID', COUNT(*), COUNT(DISTINCT CustomerID),
       COUNT(*) - COUNT(DISTINCT CustomerID) FROM staging_customers
UNION ALL SELECT 'staging_products.ProductID', COUNT(*), COUNT(DISTINCT ProductID),
       COUNT(*) - COUNT(DISTINCT ProductID) FROM staging_products;
 
 
-- 2b. Monthly_Targets uses a composite key (YearMonth and Category), so it is checked separately.
SELECT YearMonth, Category, COUNT(*) AS Occurrences
FROM staging_monthly_targets
GROUP BY YearMonth, Category HAVING COUNT(*) > 1;
 
 
-- 3a. Order IDs that appear more than once.
SELECT OrderID, COUNT(*) AS Copies
FROM staging_orders GROUP BY OrderID HAVING COUNT(*) > 1;
 
 
-- 3b. Shows each duplicate in full, so it can be confirmed the copies are
--     identical and de-duplication will not delete a different real order.
SELECT ROW_NUMBER() OVER (PARTITION BY o.OrderID ORDER BY o.OrderID) AS CopyNo,
       o.*
FROM staging_orders o
WHERE o.OrderID IN (SELECT OrderID FROM staging_orders GROUP BY OrderID HAVING COUNT(*) > 1)
ORDER BY o.OrderID, CopyNo;
 
-- 3c. A different kind of duplicate: one real entity recorded under two keys.
SELECT 'Customers.CustomerLabel' AS NaturalKey,
       COUNT(*) - COUNT(DISTINCT CustomerLabel) AS Surplus FROM staging_customers
UNION ALL SELECT 'Products.ProductName',
       COUNT(*) - COUNT(DISTINCT ProductName) FROM staging_products;
 
-- 4a. Check for missing values in every staging_orders column
SELECT SUM(NULLIF(CAST(OrderID AS CHAR),'')        IS NULL) AS OrderID,
       SUM(NULLIF(CAST(OrderDate AS CHAR),'')      IS NULL) AS OrderDate,
       SUM(NULLIF(CAST(CustomerID AS CHAR),'')     IS NULL) AS CustomerID,
       SUM(NULLIF(CAST(ProductID AS CHAR),'')      IS NULL) AS ProductID,
       SUM(NULLIF(CAST(Quantity AS CHAR),'')       IS NULL) AS Quantity,
       SUM(NULLIF(CAST(UnitPrice AS CHAR),'')      IS NULL) AS UnitPrice,
       SUM(NULLIF(CAST(DiscountPct AS CHAR),'')    IS NULL) AS DiscountPct,
       SUM(NULLIF(CAST(ShippingCost AS CHAR),'')   IS NULL) AS ShippingCost,
       SUM(NULLIF(CAST(SalesChannel AS CHAR),'')   IS NULL) AS SalesChannel,
       SUM(NULLIF(CAST(Province AS CHAR),'')       IS NULL) AS Province,
       SUM(NULLIF(CAST(DeliveryDays AS CHAR),'')   IS NULL) AS DeliveryDays,
       SUM(NULLIF(CAST(PromisedDays AS CHAR),'')   IS NULL) AS PromisedDays,
       SUM(NULLIF(CAST(OrderStatus AS CHAR),'')    IS NULL) AS OrderStatus,
       SUM(NULLIF(CAST(CustomerRating AS CHAR),'') IS NULL) AS CustomerRating
FROM staging_orders;
 
 
-- 4b. Check for missing values in every Customers column.
SELECT SUM(NULLIF(CustomerID,'')    IS NULL) AS CustomerID,
       SUM(NULLIF(CustomerLabel,'') IS NULL) AS CustomerLabel,
       SUM(NULLIF(Segment,'')       IS NULL) AS Segment,
       SUM(NULLIF(Province,'')      IS NULL) AS Province,
       SUM(NULLIF(Region,'')        IS NULL) AS Region,
       SUM(NULLIF(City,'')          IS NULL) AS City,
       SUM(NULLIF(JoinDate,'')      IS NULL) AS JoinDate
FROM staging_customers;
 
 
-- 4c. Check for missing values in every Products column.
SELECT SUM(NULLIF(ProductID,'')   IS NULL) AS ProductID,
       SUM(NULLIF(Category,'')    IS NULL) AS Category,
       SUM(NULLIF(Subcategory,'') IS NULL) AS Subcategory,
       SUM(NULLIF(ProductName,'') IS NULL) AS ProductName,
       SUM(NULLIF(UnitCost,'')    IS NULL) AS UnitCost,
       SUM(NULLIF(ListPrice,'')   IS NULL) AS ListPrice,
       SUM(NULLIF(Supplier,'')    IS NULL) AS Supplier
FROM staging_products;
 
 
-- 4d. Check for missing values in every Monthly_Targets column.
SELECT SUM(NULLIF(YearMonth,'')               IS NULL) AS YearMonth,
       SUM(NULLIF(Category,'')                IS NULL) AS Category,
       SUM(NULLIF(RevenueTarget,'')           IS NULL) AS RevenueTarget,
       SUM(NULLIF(ProfitMarginTargetPct,'')   IS NULL) AS ProfitMarginTargetPct,
       SUM(NULLIF(ReturnRateTargetPct,'')     IS NULL) AS ReturnRateTargetPct,
       SUM(NULLIF(OnTimeDeliveryTargetPct,'') IS NULL) AS OnTimeDeliveryTargetPct
FROM staging_monthly_targets;
 
-- 4e. Check for columns meant to be numeric that arrived carrying currency or percent formatting.
SELECT 'staging_orders.UnitPrice' AS Field, SUM(UnitPrice REGEXP '[$,]') AS RowsWithSymbols
FROM staging_orders
UNION ALL SELECT 'staging_orders.ShippingCost', SUM(ShippingCost REGEXP '[$,]') FROM staging_orders
UNION ALL SELECT 'staging_orders.DiscountPct',  SUM(DiscountPct REGEXP '%')     FROM staging_orders
UNION ALL SELECT 'staging_products.UnitCost',     SUM(UnitCost REGEXP '[$,]')     FROM staging_products
UNION ALL SELECT 'staging_products.ListPrice',     SUM(ListPrice REGEXP '[$,]')    FROM staging_products
UNION ALL SELECT 'staging_targets.RevenueTarget',   SUM(RevenueTarget REGEXP '[$,]') FROM staging_monthly_targets
UNION ALL SELECT 'staging_targets.ProfitMarginPct', SUM(ProfitMarginTargetPct REGEXP '%') FROM staging_monthly_targets;
 
 
-- 4f. The actual staging_orders rows behind those missing counts in query 4a.
SELECT OrderID, OrderDate, CustomerID, ProductID, UnitPrice, CustomerRating, OrderStatus,
       CONCAT_WS(', ',
           CASE WHEN NULLIF(CAST(CustomerID AS CHAR),'')     IS NULL THEN 'CustomerID'     END,
           CASE WHEN NULLIF(CAST(ProductID AS CHAR),'')      IS NULL THEN 'ProductID'      END,
           CASE WHEN NULLIF(CAST(UnitPrice AS CHAR),'')      IS NULL THEN 'UnitPrice'      END,
           CASE WHEN NULLIF(CAST(CustomerRating AS CHAR),'') IS NULL THEN 'CustomerRating' END
       ) AS MissingFields
FROM staging_orders
WHERE NULLIF(CAST(CustomerID AS CHAR),'')     IS NULL
   OR NULLIF(CAST(ProductID AS CHAR),'')      IS NULL
   OR NULLIF(CAST(UnitPrice AS CHAR),'')      IS NULL
   OR NULLIF(CAST(CustomerRating AS CHAR),'') IS NULL
ORDER BY MissingFields, OrderID;

-- 5. Delve deep into the missing customer ratings 
SELECT OrderStatus, COUNT(*) AS Orders,
       SUM(NULLIF(CAST(CustomerRating AS CHAR),'') IS NULL) AS MissingRating
FROM staging_orders GROUP BY OrderStatus;
 
 
-- 5b. Check the two missing Customers columns
SELECT c.CustomerID, c.Segment, c.Province, c.Region, c.City,
       COUNT(o.OrderID) AS OrdersPlaced
FROM staging_customers c LEFT JOIN staging_orders o ON c.CustomerID = o.CustomerID
WHERE NULLIF(c.Segment,'') IS NULL OR NULLIF(c.City,'') IS NULL
GROUP BY c.CustomerID, c.Segment, c.Province, c.Region, c.City;
 
-- 5c. Candidate cities for the customer whose city is blank.
SELECT Province, City, COUNT(*) AS Customers
FROM staging_customers WHERE Province = 'Nova Scotia' AND NULLIF(City,'') IS NOT NULL
GROUP BY Province, City;
 
-- 5d. Possible segment options in the province of the customer whose segment is blank.
SELECT Province, Segment, COUNT(*) AS Customers
FROM staging_customers WHERE Province = 'Quebec' AND NULLIF(Segment,'') IS NOT NULL
GROUP BY Province, Segment;
 
 
-- 6. Checks for dates that cannot be parsed.
SELECT OrderID, OrderDate
FROM staging_orders
WHERE NULLIF(OrderDate,'') IS NOT NULL
  AND (OrderDate NOT REGEXP '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'
       OR STR_TO_DATE(OrderDate,'%Y-%m-%d') IS NULL);
 
-- 7. Check for every rule in the data dictionary, including the ones that pass
-- So we know where to focus on for data cleaning
SELECT 'Quantity not a positive whole number' AS DictionaryRule, COUNT(*) AS Failures
FROM staging_orders WHERE Quantity + 0 <= 0
UNION ALL SELECT 'UnitPrice not positive', COUNT(*) FROM staging_orders
  WHERE NULLIF(CAST(UnitPrice AS CHAR),'') IS NOT NULL AND REPLACE(REPLACE(UnitPrice,'$',''),',','') + 0 <= 0
UNION ALL SELECT 'DiscountPct outside 0 to 0.50', COUNT(*) FROM staging_orders
  WHERE REPLACE(DiscountPct,'%','') / 100 NOT BETWEEN 0 AND 0.50
UNION ALL SELECT 'ShippingCost negative', COUNT(*) FROM staging_orders
  WHERE REPLACE(REPLACE(ShippingCost,'$',''),',','') + 0 < 0
UNION ALL SELECT 'DeliveryDays negative', COUNT(*) FROM staging_orders WHERE DeliveryDays + 0 < 0
UNION ALL SELECT 'PromisedDays negative', COUNT(*) FROM staging_orders WHERE PromisedDays + 0 < 0
UNION ALL SELECT 'CustomerRating outside 1 to 5', COUNT(*) FROM staging_orders
  WHERE NULLIF(CAST(CustomerRating AS CHAR),'') IS NOT NULL AND CustomerRating + 0 NOT BETWEEN 1 AND 5
UNION ALL SELECT 'SalesChannel not a valid value', COUNT(*) FROM staging_orders
  WHERE SalesChannel NOT IN ('Online','Store','Marketplace')
UNION ALL SELECT 'OrderStatus not a valid value', COUNT(*) FROM staging_orders
  WHERE OrderStatus NOT IN ('Completed','Returned','Cancelled')
UNION ALL SELECT 'Products UnitCost >= ListPrice', COUNT(*) FROM staging_products
  WHERE REPLACE(REPLACE(UnitCost,'$',''),',','') + 0
     >= REPLACE(REPLACE(ListPrice,'$',''),',','') + 0;
 
 
-- 7b. The individual rows behind the rules that failed.
SELECT OrderID, 'Quantity' AS Field, Quantity AS BadValue FROM staging_orders WHERE Quantity + 0 <= 0
UNION ALL SELECT OrderID, 'DiscountPct', DiscountPct FROM staging_orders
  WHERE REPLACE(DiscountPct,'%','') / 100 > 0.50
UNION ALL SELECT OrderID, 'ShippingCost', ShippingCost FROM staging_orders
  WHERE REPLACE(REPLACE(ShippingCost,'$',''),',','') + 0 < 0
UNION ALL SELECT OrderID, 'CustomerRating', CustomerRating FROM staging_orders
  WHERE NULLIF(CAST(CustomerRating AS CHAR),'') IS NOT NULL AND CustomerRating + 0 NOT BETWEEN 1 AND 5
ORDER BY Field, OrderID;
 
 
-- 8a. Lists every distinct value held by each categorical column, with how often it occurs.
SELECT Field, Label, COUNT(*) AS RowCnt
FROM (
    SELECT 'Orders.Province'      AS Field, Province     COLLATE utf8mb4_bin AS Label FROM staging_orders
    UNION ALL SELECT 'Orders.SalesChannel',  SalesChannel COLLATE utf8mb4_bin FROM staging_orders
    UNION ALL SELECT 'Orders.OrderStatus',   OrderStatus  COLLATE utf8mb4_bin FROM staging_orders
    UNION ALL SELECT 'Customers.Province',   Province     COLLATE utf8mb4_bin FROM staging_customers
    UNION ALL SELECT 'Customers.Region',     Region       COLLATE utf8mb4_bin FROM staging_customers
    UNION ALL SELECT 'Products.Category',    Category     COLLATE utf8mb4_bin FROM staging_products
    UNION ALL SELECT 'Products.Subcategory', Subcategory  COLLATE utf8mb4_bin FROM staging_products
    UNION ALL SELECT 'Products.Supplier',    Supplier     COLLATE utf8mb4_bin FROM staging_products
) labels
GROUP BY Field, Label
ORDER BY Field, Label;
 
-- 8b. Check which individual records hold the odd labelling found in 8a.
SELECT 'Orders.Province' AS Field, OrderID AS RecordID, Province AS OddValue
FROM staging_orders
WHERE Province COLLATE utf8mb4_bin NOT IN
      ('Alberta','British Columbia','Manitoba','Nova Scotia','Ontario','Quebec')
UNION ALL SELECT 'Customers.Province', CustomerID, Province FROM staging_customers
WHERE Province COLLATE utf8mb4_bin NOT IN
      ('Alberta','British Columbia','Manitoba','Nova Scotia','Ontario','Quebec')
UNION ALL SELECT 'Customers.Region', CustomerID, Region FROM staging_customers
WHERE Region COLLATE utf8mb4_bin NOT IN ('Central','East','West','Prairies','Atlantic')
UNION ALL SELECT 'Products.Category', ProductID, Category FROM staging_products
WHERE Category COLLATE utf8mb4_bin NOT IN
      ('Technology','Furniture','Office Supplies','Outdoor & Recreation')
UNION ALL SELECT 'Products.Subcategory', ProductID, Subcategory FROM staging_products
WHERE Subcategory COLLATE utf8mb4_bin <> CONCAT(UPPER(LEFT(Subcategory,1)), SUBSTRING(Subcategory,2))
UNION ALL SELECT 'Products.Supplier', ProductID, Supplier FROM staging_products
WHERE Supplier COLLATE utf8mb4_bin <> CONCAT(UPPER(LEFT(Supplier,1)), SUBSTRING(Supplier,2))
ORDER BY Field, RecordID;
 
 
-- 9. Query 8 says WHICH category labels are odd
-- now we want to see what those labels should be for our data cleaning step
SELECT Subcategory, Category, COUNT(*) AS Products
FROM (SELECT Subcategory COLLATE utf8mb4_bin AS Subcategory, Category FROM staging_products) p
GROUP BY Subcategory, Category
ORDER BY Subcategory, Category;
 
 
-- 10. Check for unmatched keys as mentioned in the data profiling instruction
SELECT SUM(c.CustomerID IS NULL) AS OrdersNoCustomerMatch,
       SUM(p.ProductID  IS NULL) AS OrdersNoProductMatch
FROM staging_orders o
LEFT JOIN staging_customers c ON o.CustomerID = c.CustomerID
LEFT JOIN staging_products  p ON o.ProductID  = p.ProductID
WHERE NULLIF(CAST(o.CustomerID AS CHAR),'') IS NOT NULL AND NULLIF(CAST(o.ProductID AS CHAR),'') IS NOT NULL;
 
 
-- 11a. Check that every Province and Region moves together,
--      i.e. every province should be mapped to one region.
SELECT Province, Region, COUNT(*) AS Customers
FROM staging_customers
GROUP BY Province, Region
ORDER BY Province, Customers DESC;
 
 
-- 11b. In 11a we  saw the province - region pairing that had 
-- just one customer in their pairing, now let's see which rows they are
-- noting this helps with data cleaning step when we have to fix this pairing
-- to the correct pairing
SELECT c.CustomerID, c.Province, c.Region, c.City
FROM staging_customers c
JOIN (SELECT Province, Region FROM staging_customers
      GROUP BY Province, Region HAVING COUNT(*) <= 2) rare
  ON c.Province = rare.Province AND c.Region = rare.Region
ORDER BY c.CustomerID;
 
 
-- Let's check for outliers in price to make sure that the inputted prices are within a 
-- reasonable range

-- 12a. Look at every product, sort by most expensive product
SELECT ProductID, Category, Subcategory, ProductName,
       REPLACE(REPLACE(UnitCost,'$',''),',','')  + 0 AS UnitCost,
       REPLACE(REPLACE(ListPrice,'$',''),',','') + 0 AS ListPrice
FROM staging_products
ORDER BY UnitCost DESC;
 
 
-- 12b. How far order prices sit from the product's list price, as a
--      percentage. A large figure either way would mean mis-keyed prices.
SELECT ROUND(MIN(100 * REPLACE(REPLACE(o.UnitPrice,'$',''),',','')
                     / REPLACE(REPLACE(p.ListPrice,'$',''),',','') - 100), 1) AS MostBelowListPct,
       ROUND(MAX(100 * REPLACE(REPLACE(o.UnitPrice,'$',''),',','')
                     / REPLACE(REPLACE(p.ListPrice,'$',''),',','') - 100), 1) AS MostAboveListPct
FROM staging_orders o JOIN staging_products p ON o.ProductID = p.ProductID
WHERE NULLIF(CAST(o.UnitPrice AS CHAR),'') IS NOT NULL;
 
 
-- 13. Delivery days by channel, we want to make sure there are no incorrect delivery
-- days numbers for min and maximum and if there are, it should be one that make sense
SELECT SalesChannel, COUNT(*) AS Orders,
       MIN(DeliveryDays + 0) AS MinDays, MAX(DeliveryDays + 0) AS MaxDays,
       SUM(DeliveryDays + 0 = 0 AND PromisedDays + 0 = 0) AS ZeroMinZeroMaxRows
FROM staging_orders GROUP BY SalesChannel;
 
 
-- 14. Check for Orders that were dated before the customer joined
SELECT COUNT(*) AS OrdersBeforeJoinDate
FROM staging_orders o JOIN staging_customers c ON o.CustomerID = c.CustomerID
WHERE CASE WHEN o.OrderDate REGEXP '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'
           THEN STR_TO_DATE(o.OrderDate,'%Y-%m-%d') END
    < STR_TO_DATE(c.JoinDate,'%Y-%m-%d');
 
-- 14b. A sample of orders before joindate
SELECT o.OrderID,
       STR_TO_DATE(o.OrderDate,'%Y-%m-%d') AS OrderDate,
       STR_TO_DATE(c.JoinDate,'%Y-%m-%d')  AS JoinDate
FROM staging_orders o JOIN staging_customers c ON o.CustomerID = c.CustomerID
WHERE CASE WHEN o.OrderDate REGEXP '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'
           THEN STR_TO_DATE(o.OrderDate,'%Y-%m-%d') END
    < STR_TO_DATE(c.JoinDate,'%Y-%m-%d')
ORDER BY o.OrderID
LIMIT 10;


 
/* =====================================================================
   TASK 2 - DATA CLEANING STEP
   ===================================================================== */

DROP TABLE IF EXISTS clean_orders;
DROP TABLE IF EXISTS clean_customers;
DROP TABLE IF EXISTS clean_products;
DROP TABLE IF EXISTS clean_monthly_targets;
 
 
-- Create clean_products tables from corresponding staging table

CREATE TABLE clean_products (
    ProductID        VARCHAR(10) PRIMARY KEY,
    Category         VARCHAR(30),
    Subcategory      VARCHAR(30),
    ProductName      VARCHAR(100),
    UnitCost         DECIMAL(8,2),    -- max 547.15
    ListPrice        DECIMAL(8,2),    -- max 823.83
    Supplier         VARCHAR(100),
    DataQualityFlag  VARCHAR(80)
) CHARACTER SET utf8mb4;
 
-- Load: currency text to DECIMAL. Labels left exactly as supplied.
INSERT INTO clean_products
SELECT ProductID, Category, Subcategory, ProductName,
       CAST(REPLACE(REPLACE(UnitCost, '$',''),',','') AS DECIMAL(8,2)),
       CAST(REPLACE(REPLACE(ListPrice,'$',''),',','') AS DECIMAL(8,2)),
       Supplier, 'OK'
FROM staging_products;
 
-- Issue 16. Category re-derived from the subcategory hierarchy.
UPDATE clean_products
SET Category = 'Technology',
    DataQualityFlag = CONCAT_WS('|', NULLIF(DataQualityFlag,'OK'), 'CATEGORY_CORRECTED')
WHERE Subcategory COLLATE utf8mb4_bin IN ('Laptops','Accessories','Audio')
  AND Category <> 'Technology';
 
-- Issue 17. Label capitalisation. The flag is set first, because a later SET
--           clause would see the already-corrected value and never fire.
UPDATE clean_products
SET DataQualityFlag = CONCAT_WS('|', NULLIF(DataQualityFlag,'OK'),
        CASE WHEN Subcategory COLLATE utf8mb4_bin = 'writing'          THEN 'SUBCATEGORY_CASE_FIXED' END,
        CASE WHEN Supplier    COLLATE utf8mb4_bin = 'summit wholesale' THEN 'SUPPLIER_CASE_FIXED'    END),
    Subcategory = CASE WHEN Subcategory COLLATE utf8mb4_bin = 'writing'
                       THEN 'Writing' ELSE Subcategory END,
    Supplier    = CASE WHEN Supplier COLLATE utf8mb4_bin = 'summit wholesale'
                       THEN 'Summit Wholesale' ELSE Supplier END
WHERE Subcategory COLLATE utf8mb4_bin = 'writing'
   OR Supplier    COLLATE utf8mb4_bin = 'summit wholesale';
 
-- Issue 18. Cost outlier kept unchanged, flagged only.
UPDATE clean_products
SET DataQualityFlag = CONCAT_WS('|', NULLIF(DataQualityFlag,'OK'), 'COST_OUTLIER')
WHERE ProductID = 'P1005';
 
 
-- Create clean_customers tables from corresponding staging table

CREATE TABLE clean_customers (
    CustomerID       VARCHAR(10) PRIMARY KEY,
    CustomerLabel    VARCHAR(100),
    Segment          VARCHAR(30),
    Province         VARCHAR(30),
    Region           VARCHAR(20),
    City             VARCHAR(50),
    JoinDate         DATE,
    DataQualityFlag  VARCHAR(80)
) CHARACTER SET utf8mb4;
 
-- Load: JoinDate to DATE, blanks to NULL. Values left as supplied.
INSERT INTO clean_customers
SELECT CustomerID, CustomerLabel, NULLIF(Segment,''), Province, Region,
       NULLIF(City,''), STR_TO_DATE(JoinDate,'%Y-%m-%d'), 'OK'
FROM staging_customers;
 
-- Issue 14. Province contradicts City and Region; City is the trusted field.
UPDATE clean_customers
SET Province = 'Quebec',
    DataQualityFlag = CONCAT_WS('|', NULLIF(DataQualityFlag,'OK'), 'PROVINCE_CORRECTED')
WHERE Province = 'ON' AND City = 'Montreal';
 
-- Issue 15. Flag the invalid region label, then re-derive every region from
--           Province so the two can no longer disagree.
UPDATE clean_customers
SET DataQualityFlag = CONCAT_WS('|', NULLIF(DataQualityFlag,'OK'), 'REGION_CORRECTED')
WHERE Region NOT IN ('Central','East','West','Prairies','Atlantic');
 
UPDATE clean_customers
SET Region = CASE Province WHEN 'Ontario'          THEN 'Central'
                           WHEN 'Quebec'           THEN 'East'
                           WHEN 'British Columbia' THEN 'West'
                           WHEN 'Alberta'          THEN 'Prairies'
                           WHEN 'Manitoba'         THEN 'Prairies'
                           WHEN 'Nova Scotia'      THEN 'Atlantic' END;
 
-- Issue 19. Missing segment labelled, not guessed.
UPDATE clean_customers
SET Segment = 'Unknown',
    DataQualityFlag = CONCAT_WS('|', NULLIF(DataQualityFlag,'OK'), 'MISSING_SEGMENT')
WHERE Segment IS NULL;
 
-- Issue 20. Missing city labelled, not guessed.
UPDATE clean_customers
SET City = 'Unknown',
    DataQualityFlag = CONCAT_WS('|', NULLIF(DataQualityFlag,'OK'), 'MISSING_CITY')
WHERE City IS NULL;
 
 
 
-- Create clean_monthly_targets tables from corresponding staging table
-- To note, profiling step found no issues here, so this is a cleaning just for 
-- formatting the tables

CREATE TABLE clean_monthly_targets (
    YearMonth                VARCHAR(7),
    MonthStart               DATE,
    Category                 VARCHAR(30),
    RevenueTarget            DECIMAL(10,2), 
    ProfitMarginTargetPct    DECIMAL(5,4),
    ReturnRateTargetPct      DECIMAL(5,4),
    OnTimeDeliveryTargetPct  DECIMAL(5,4),
    PRIMARY KEY (YearMonth, Category)
) CHARACTER SET utf8mb4;
 
INSERT INTO clean_monthly_targets
SELECT YearMonth,
       STR_TO_DATE(CONCAT(YearMonth,'-01'),'%Y-%m-%d'),
       Category,
       CAST(REPLACE(REPLACE(RevenueTarget,'$',''),',','') AS DECIMAL(10,2)),
       CAST(REPLACE(ProfitMarginTargetPct,'%','')   / 100 AS DECIMAL(5,4)),
       CAST(REPLACE(ReturnRateTargetPct,'%','')     / 100 AS DECIMAL(5,4)),
       CAST(REPLACE(OnTimeDeliveryTargetPct,'%','') / 100 AS DECIMAL(5,4))
FROM staging_monthly_targets;
 
 
-- Create clean_orders tables from corresponding staging table.

CREATE TABLE clean_orders (
    OrderID             VARCHAR(10) PRIMARY KEY,
    OrderDate           DATE,
    CustomerID          VARCHAR(10),
    ProductID           VARCHAR(10),
    Quantity            INT,
    UnitPrice           DECIMAL(8,2),   
    DiscountPct         DECIMAL(5,4),   
    ShippingCost        DECIMAL(8,2),  
    SalesChannel        VARCHAR(20),
    Province            VARCHAR(30),
    DeliveryDays        INT,
    PromisedDays        INT,
    OrderStatus         VARCHAR(20),
    CustomerRating      INT,
    DataQualityFlag     VARCHAR(120),
    IncludeInKPI        TINYINT,
    IncludeInMarginKPI  TINYINT
) CHARACTER SET utf8mb4;
 
/* Load. Issues 1 (duplicate orders) and 21 (currency and percent text) will be handled
   here because they must happen before the values can be typed. Bad dates and
   out-of-range discounts (range from 0 - 0.50) arrive as NULL and are flagged below. */
INSERT INTO clean_orders
WITH dedup AS (
    SELECT o.*, ROW_NUMBER() OVER (PARTITION BY OrderID ORDER BY OrderID) AS rn
    FROM staging_orders o
)
SELECT
    OrderID,
    /* Regex checks month 01-12 and day 01-31 before parsing, so bad dates
       never reach STR_TO_DATE, which would abort the INSERT in strict mode */
    STR_TO_DATE(CASE WHEN OrderDate REGEXP
                     '^[0-9]{4}-(0[1-9]|1[0-2])-(0[1-9]|[12][0-9]|3[01])$'
                     THEN OrderDate END, '%Y-%m-%d'),
    NULLIF(CustomerID,''),
    NULLIF(ProductID,''),
    CAST(NULLIF(CAST(Quantity AS CHAR),'') AS SIGNED),
    CAST(NULLIF(REPLACE(REPLACE(UnitPrice,'$',''),',',''),'') AS DECIMAL(8,2)),
    CASE WHEN REPLACE(DiscountPct,'%','') / 100 BETWEEN 0 AND 0.50
         THEN CAST(REPLACE(DiscountPct,'%','') / 100 AS DECIMAL(5,4)) END,
    CAST(REPLACE(REPLACE(ShippingCost,'$',''),',','') AS DECIMAL(8,2)),
    SalesChannel,
    Province,
    CAST(NULLIF(CAST(DeliveryDays AS CHAR),'') AS SIGNED),
    CAST(NULLIF(CAST(PromisedDays AS CHAR),'') AS SIGNED),
    OrderStatus,
    CAST(NULLIF(CAST(CustomerRating AS CHAR),'') AS SIGNED),
    'OK', 1, 1
FROM dedup WHERE rn = 1;
 
-- Issue 2. Unparseable dates; nulled by the load above, flagged here.
UPDATE clean_orders
SET DataQualityFlag = CONCAT_WS('|', NULLIF(DataQualityFlag,'OK'), 'INVALID_DATE')
WHERE OrderDate IS NULL;
 
-- Issue 3. Missing customer key.
UPDATE clean_orders
SET CustomerID = 'UNKNOWN',
    DataQualityFlag = CONCAT_WS('|', NULLIF(DataQualityFlag,'OK'), 'MISSING_CUSTOMER')
WHERE CustomerID IS NULL;
 
-- Issue 5. Missing price imputed from the product's list price. Runs before
--          issue 4 so the key is still available to look the price up with.
UPDATE clean_orders c JOIN clean_products p ON c.ProductID = p.ProductID
SET c.UnitPrice = p.ListPrice,
    c.DataQualityFlag = CONCAT_WS('|', NULLIF(c.DataQualityFlag,'OK'), 'IMPUTED_PRICE')
WHERE c.UnitPrice IS NULL;
 
-- Issue 4. Missing product key.
UPDATE clean_orders
SET ProductID = 'UNKNOWN',
    DataQualityFlag = CONCAT_WS('|', NULLIF(DataQualityFlag,'OK'), 'MISSING_PRODUCT')
WHERE ProductID IS NULL;
 
-- Issue 6. Quantity must be a positive whole number.
UPDATE clean_orders
SET Quantity = NULL,
    DataQualityFlag = CONCAT_WS('|', NULLIF(DataQualityFlag,'OK'), 'INVALID_QUANTITY')
WHERE Quantity <= 0;
 
-- Issue 7. Discounts typed as whole percentages; divide by 100 a second time.
UPDATE clean_orders c JOIN staging_orders o ON c.OrderID = o.OrderID
SET c.DiscountPct = CAST(REPLACE(o.DiscountPct,'%','') / 10000 AS DECIMAL(5,4)),
    c.DataQualityFlag = CONCAT_WS('|', NULLIF(c.DataQualityFlag,'OK'), 'RESCALED_DISCOUNT')
WHERE c.DiscountPct IS NULL;
 
-- Issue 8. Negative shipping replaced with the average for that province and
--          channel, computed from the orders that are not negative. Store
--          orders average 0.00, so they land at zero without a special rule.
UPDATE clean_orders c
JOIN (SELECT Province, SalesChannel, ROUND(AVG(ShippingCost),2) AS AvgShip
      FROM clean_orders WHERE ShippingCost >= 0
      GROUP BY Province, SalesChannel) a
  ON a.Province = c.Province AND a.SalesChannel = c.SalesChannel
SET c.ShippingCost = a.AvgShip,
    c.DataQualityFlag = CONCAT_WS('|', NULLIF(c.DataQualityFlag,'OK'), 'NEGATIVE_SHIPPING')
WHERE c.ShippingCost < 0;
 
-- Issue 9. Rating is a 1 to 5 scale.
UPDATE clean_orders
SET CustomerRating = NULL,
    DataQualityFlag = CONCAT_WS('|', NULLIF(DataQualityFlag,'OK'), 'INVALID_RATING')
WHERE CustomerRating NOT BETWEEN 1 AND 5;
 
-- Issue 11. Province abbreviations and the accented spelling.
UPDATE clean_orders
SET Province = CASE WHEN Province = 'AB'           THEN 'Alberta'
                    WHEN Province = 'BC'           THEN 'British Columbia'
                    WHEN Province = 'NS'           THEN 'Nova Scotia'
                    WHEN Province IN ('ON','Ont.') THEN 'Ontario'
                    ELSE 'Quebec' END,
    DataQualityFlag = CONCAT_WS('|', NULLIF(DataQualityFlag,'OK'), 'PROVINCE_STANDARDIZED')
WHERE Province COLLATE utf8mb4_bin NOT IN
      ('Alberta','British Columbia','Manitoba','Nova Scotia','Ontario','Quebec');
 
-- Issue 13. Ordered before joining. Kept unchanged, flagged only - unresolved.
UPDATE clean_orders c JOIN clean_customers k ON c.CustomerID = k.CustomerID
SET c.DataQualityFlag = CONCAT_WS('|', NULLIF(c.DataQualityFlag,'OK'), 'ORDER_BEFORE_JOINDATE')
WHERE c.OrderDate < k.JoinDate;
 
-- KPI eligibility. An order with no quantity or no price cannot be measured;
-- one with no product key has no cost, so it cannot enter a margin.
UPDATE clean_orders
SET IncludeInKPI       = (Quantity IS NOT NULL AND UnitPrice IS NOT NULL),
    IncludeInMarginKPI = (Quantity IS NOT NULL AND UnitPrice IS NOT NULL
                          AND ProductID <> 'UNKNOWN');
 
 
/* =====================================================================
   DATA VALIDATION - To confirm all the cleaning queries done above
   ===================================================================== */
 
-- V1. Row reconciliation between the staging and cleaned tables.
SELECT 'Orders'   AS TableName, (SELECT COUNT(*) FROM staging_orders) AS StagingRows,
       (SELECT COUNT(*) FROM clean_orders) AS CleanRows
UNION ALL SELECT 'Customers', (SELECT COUNT(*) FROM staging_customers), (SELECT COUNT(*) FROM clean_customers)
UNION ALL SELECT 'Products',  (SELECT COUNT(*) FROM staging_products),  (SELECT COUNT(*) FROM clean_products)
UNION ALL SELECT 'Targets',   (SELECT COUNT(*) FROM staging_monthly_targets), (SELECT COUNT(*) FROM clean_monthly_targets);
 
 
-- V2. How many rows in clean_orders received each treatment.
SELECT DataQualityFlag, COUNT(*) AS Orders
FROM clean_orders GROUP BY DataQualityFlag ORDER BY COUNT(*) DESC;
 
 
-- V3. Every rule re-tested on the cleaned tables; all counts must be zero.
SELECT 'Quantity <= 0' AS Rule_, COUNT(*) AS Bad FROM clean_orders WHERE Quantity <= 0
UNION ALL SELECT 'DiscountPct > 0.50', COUNT(*) FROM clean_orders WHERE DiscountPct > 0.50
UNION ALL SELECT 'ShippingCost < 0',   COUNT(*) FROM clean_orders WHERE ShippingCost < 0
UNION ALL SELECT 'Rating outside 1-5', COUNT(*) FROM clean_orders WHERE CustomerRating NOT BETWEEN 1 AND 5
UNION ALL SELECT 'Bad province label', COUNT(*) FROM clean_orders
     WHERE Province COLLATE utf8mb4_bin NOT IN
           ('Alberta','British Columbia','Manitoba','Nova Scotia','Ontario','Quebec')
UNION ALL SELECT 'Bad product category', COUNT(*) FROM clean_products
     WHERE Category NOT IN ('Technology','Furniture','Office Supplies','Outdoor & Recreation')
UNION ALL SELECT 'Province/region contradiction', COUNT(*) FROM clean_customers c
     WHERE c.Region <> CASE c.Province WHEN 'Ontario' THEN 'Central' WHEN 'Quebec' THEN 'East'
                                       WHEN 'British Columbia' THEN 'West' WHEN 'Alberta' THEN 'Prairies'
                                       WHEN 'Manitoba' THEN 'Prairies' WHEN 'Nova Scotia' THEN 'Atlantic' END
UNION ALL SELECT 'Target pct outside 0-1', COUNT(*) FROM clean_monthly_targets
     WHERE ProfitMarginTargetPct NOT BETWEEN 0 AND 1 OR ReturnRateTargetPct NOT BETWEEN 0 AND 1;
 
 
-- V4. Product hierarchy restored to twelve products per category.
SELECT Category, COUNT(*) AS Products FROM clean_products GROUP BY Category;
 
 
-- V5. Check that the staging tables were never modified such as checking for a 
-- bad date found in profiling and bad discount range
SELECT COUNT(*) AS StagingRows,
       SUM(OrderDate = 'not recorded') AS BadDateStillThere,
       SUM(DiscountPct = '1500%')      AS BadDiscountStillThere
FROM staging_orders;

 
-- V6a. Orders: every value the cleaning script changed, before and after.
SELECT 'OrderDate' AS Field, c.OrderID AS RecordID, s.OrderDate AS BeforeValue,
       IFNULL(CAST(c.OrderDate AS CHAR),'(null)') AS AfterValue, c.DataQualityFlag AS Flag
FROM clean_orders c JOIN staging_orders s ON c.OrderID = s.OrderID
WHERE c.DataQualityFlag LIKE '%INVALID_DATE%'
UNION ALL SELECT 'CustomerID', c.OrderID, '(blank)', c.CustomerID, c.DataQualityFlag
FROM clean_orders c WHERE c.DataQualityFlag LIKE '%MISSING_CUSTOMER%'
UNION ALL SELECT 'ProductID', c.OrderID, '(blank)', c.ProductID, c.DataQualityFlag
FROM clean_orders c WHERE c.DataQualityFlag LIKE '%MISSING_PRODUCT%'
UNION ALL SELECT 'UnitPrice', c.OrderID, '(blank)', c.UnitPrice, c.DataQualityFlag
FROM clean_orders c WHERE c.DataQualityFlag LIKE '%IMPUTED_PRICE%'
UNION ALL SELECT 'Quantity', c.OrderID, s.Quantity, '(null)', c.DataQualityFlag
FROM clean_orders c JOIN staging_orders s ON c.OrderID = s.OrderID
WHERE c.DataQualityFlag LIKE '%INVALID_QUANTITY%'
UNION ALL SELECT 'DiscountPct', c.OrderID, s.DiscountPct, c.DiscountPct, c.DataQualityFlag
FROM clean_orders c JOIN staging_orders s ON c.OrderID = s.OrderID
WHERE c.DataQualityFlag LIKE '%RESCALED_DISCOUNT%'
UNION ALL SELECT 'ShippingCost', c.OrderID, s.ShippingCost, c.ShippingCost, c.DataQualityFlag
FROM clean_orders c JOIN staging_orders s ON c.OrderID = s.OrderID
WHERE c.DataQualityFlag LIKE '%NEGATIVE_SHIPPING%'
UNION ALL SELECT 'CustomerRating', c.OrderID, s.CustomerRating, '(null)', c.DataQualityFlag
FROM clean_orders c JOIN staging_orders s ON c.OrderID = s.OrderID
WHERE c.DataQualityFlag LIKE '%INVALID_RATING%'
UNION ALL SELECT 'Province', c.OrderID, s.Province, c.Province, c.DataQualityFlag
FROM clean_orders c JOIN staging_orders s ON c.OrderID = s.OrderID
WHERE c.DataQualityFlag LIKE '%PROVINCE_STANDARDIZED%'
ORDER BY Field, RecordID;
 
 
-- V6b. Customers: every value the cleaning script changed, before and after.
SELECT 'Province' AS Field, c.CustomerID AS RecordID, s.Province AS BeforeValue,
       c.Province AS AfterValue, c.DataQualityFlag AS Flag
FROM clean_customers c JOIN staging_customers s ON c.CustomerID = s.CustomerID
WHERE c.DataQualityFlag LIKE '%PROVINCE_CORRECTED%'
UNION ALL SELECT 'Region', c.CustomerID, s.Region, c.Region, c.DataQualityFlag
FROM clean_customers c JOIN staging_customers s ON c.CustomerID = s.CustomerID
WHERE c.DataQualityFlag LIKE '%REGION_CORRECTED%'
UNION ALL SELECT 'Segment', c.CustomerID, '(blank)', c.Segment, c.DataQualityFlag
FROM clean_customers c WHERE c.DataQualityFlag LIKE '%MISSING_SEGMENT%'
UNION ALL SELECT 'City', c.CustomerID, '(blank)', c.City, c.DataQualityFlag
FROM clean_customers c WHERE c.DataQualityFlag LIKE '%MISSING_CITY%'
ORDER BY Field, RecordID;
 
 
-- V6c. Products: every value the cleaning script changed, before and after.
SELECT 'Category' AS Field, c.ProductID AS RecordID, s.Category AS BeforeValue,
       c.Category AS AfterValue, c.DataQualityFlag AS Flag
FROM clean_products c JOIN staging_products s ON c.ProductID = s.ProductID
WHERE c.DataQualityFlag LIKE '%CATEGORY_CORRECTED%'
UNION ALL SELECT 'Subcategory', c.ProductID, s.Subcategory, c.Subcategory, c.DataQualityFlag
FROM clean_products c JOIN staging_products s ON c.ProductID = s.ProductID
WHERE c.DataQualityFlag LIKE '%SUBCATEGORY_CASE_FIXED%'
UNION ALL SELECT 'Supplier', c.ProductID, s.Supplier, c.Supplier, c.DataQualityFlag
FROM clean_products c JOIN staging_products s ON c.ProductID = s.ProductID
WHERE c.DataQualityFlag LIKE '%SUPPLIER_CASE_FIXED%'
ORDER BY Field, RecordID;



/* =====================================================================
   TASK 3 - DATA INTEGRATION AND MODELLING
   ===================================================================== */


/* =====================================================================
   STEP 1: CHECK THAT ORDERS MATCH THEIR CUSTOMERS AND PRODUCTS
   ===================================================================== */

-- Every order should point to a real customer (CustomerID)
-- and a real product (ProductID).
-- This query counts the orders that do NOT match, first before
-- cleaning and then after cleaning.

-- How to read the result:
-- - TotalOrders is lower after cleaning because duplicate orders
--   were removed in Task 2.
-- - After cleaning, orders with a missing key were given the value 'UNKNOWN'.
--   'UNKNOWN' is not in the Customers or Products tables, so these orders
--   still show as unmatched. This is on purpose. We kept these orders
--   and flagged them instead of deleting them or guessing the key.

SELECT 'Before Cleaning' AS DataStage, COUNT(*) AS TotalOrders,
       SUM(NOT EXISTS (SELECT 1 FROM staging_customers c WHERE c.CustomerID = o.CustomerID)) AS UnmatchedCustomers,
       SUM(NOT EXISTS (SELECT 1 FROM staging_products p WHERE p.ProductID = o.ProductID)) AS UnmatchedProducts
FROM staging_orders o
UNION ALL
SELECT 'After Cleaning', COUNT(*),
       SUM(NOT EXISTS (SELECT 1 FROM clean_customers c WHERE c.CustomerID = o.CustomerID)),
       SUM(NOT EXISTS (SELECT 1 FROM clean_products p WHERE p.ProductID = o.ProductID))
FROM clean_orders o;


-- Show the actual orders that still have no match after cleaning.
-- Each one should have the key 'UNKNOWN' and a flag in DataQualityFlag
-- (MISSING_CUSTOMER or MISSING_PRODUCT) explaining why.

SELECT o.OrderID,
       o.CustomerID,
       o.ProductID,
       o.DataQualityFlag,
       CASE WHEN c.CustomerID IS NULL THEN 'Unmatched' ELSE 'Matched' END AS CustomerMatch,
       CASE WHEN p.ProductID  IS NULL THEN 'Unmatched' ELSE 'Matched' END AS ProductMatch
FROM clean_orders o
LEFT JOIN clean_customers c ON o.CustomerID = c.CustomerID
LEFT JOIN clean_products  p ON o.ProductID  = p.ProductID
WHERE c.CustomerID IS NULL
   OR p.ProductID  IS NULL;

/* =====================================================================
   STEP 2: CREATE THE INTEGRATED ORDERS TABLE
   ===================================================================== */

-- STEP 2: INTEGRATE THE CLEANED TABLES
-- Combine orders with customer and product information.
-- LEFT JOIN keeps all orders, even when a customer
-- or product record is missing.
-- The original cleaned tables are not changed.

CREATE OR REPLACE VIEW prepared_orders AS
SELECT
    o.*,
    DATE_FORMAT(o.OrderDate, '%Y-%m') AS YearMonth,
    c.Segment     AS CustomerSegment,
    c.Region      AS CustomerRegion,
    c.Province    AS CustomerProvince,
    p.Category    AS ProductCategory,
    p.Subcategory AS ProductSubcategory,
    p.UnitCost,
    p.ListPrice
FROM clean_orders o
LEFT JOIN clean_customers c ON o.CustomerID = c.CustomerID
LEFT JOIN clean_products  p ON o.ProductID  = p.ProductID;

-- Check the first 10 records of the integrated data.

SELECT *
FROM prepared_orders
LIMIT 10;


/* =====================================================================
   STEP 3: CONNECT ACTUAL ORDERS TO MONTHLY TARGETS
   ===================================================================== */

-- Group orders by month and product category.
-- DATE_FORMAT converts OrderDate into YearMonth (YYYY-MM).
-- ProductCategory comes from the Products table in Step 2.
-- This summary will be used to match monthly targets.

CREATE OR REPLACE VIEW monthly_actuals AS
SELECT
    YearMonth,
    ProductCategory AS Category,
    COUNT(*) AS TotalOrders
FROM prepared_orders
WHERE OrderDate IS NOT NULL
  AND ProductCategory IS NOT NULL
GROUP BY YearMonth, ProductCategory;


-- Connect the monthly order summary to the corresponding targets.
-- LEFT JOIN preserves actual month-category combinations even
-- when no matching target exists.

DROP VIEW IF EXISTS monthly_actuals_targets;

CREATE VIEW monthly_actuals_targets AS
SELECT
    a.YearMonth,
    a.Category,
    a.TotalOrders,
    t.RevenueTarget,
    t.ProfitMarginTargetPct,
    t.ReturnRateTargetPct,
    t.OnTimeDeliveryTargetPct
FROM monthly_actuals a
LEFT JOIN clean_monthly_targets t
    ON a.YearMonth = t.YearMonth
   AND a.Category  = t.Category;

-- Review the connected monthly data.
SELECT *
FROM monthly_actuals_targets
ORDER BY YearMonth, Category;


/* =====================================================================
   STEP 4: VALIDATE THE INTEGRATED DATA
   ===================================================================== */

-- 4a. Check that joining Customers and Products did not remove
-- or duplicate orders. Both counts should be equal.

SELECT
    (SELECT COUNT(*) FROM clean_orders) AS CleanOrders,
    (SELECT COUNT(*) FROM prepared_orders) AS PreparedOrders;


-- 4b. Check that each OrderID appears only once.
-- No rows should be returned.

SELECT OrderID, COUNT(*) AS Occurrences
FROM prepared_orders
GROUP BY OrderID
HAVING COUNT(*) > 1;


-- 4c. Check for actual month-category combinations without targets.

SELECT
    a.YearMonth,
    a.Category,
    a.TotalOrders
FROM monthly_actuals a
LEFT JOIN clean_monthly_targets t
    ON a.YearMonth = t.YearMonth
   AND a.Category = t.Category
WHERE t.YearMonth IS NULL;


-- 4d. Check for monthly targets without corresponding actual orders.

SELECT
    t.YearMonth,
    t.Category
FROM clean_monthly_targets t
LEFT JOIN monthly_actuals a
    ON t.YearMonth = a.YearMonth
   AND t.Category = a.Category
WHERE a.YearMonth IS NULL;

-- 4e. Orders excluded from monthly_actuals
SELECT
  (SELECT COUNT(*) FROM prepared_orders)             AS AllOrders,
  (SELECT SUM(TotalOrders) FROM monthly_actuals)     AS InMonthlyActuals,
  (SELECT COUNT(*) FROM prepared_orders
     WHERE OrderDate IS NULL OR ProductCategory IS NULL) AS ExcludedOrders;

/* =====================================================================
   TASK 4 - CALCULATED FIELDS STEP
   ===================================================================== */

-- Built on prepared_orders since it already has unit cost, category and YearMonth.
-- Revenue and costs only count Completed orders.
-- Gross Profit and Margin are in the outer query because they use NetRevenue and TotalCost.

CREATE OR REPLACE VIEW order_metrics AS
SELECT
    m.*,
    -- Gross Profit = Net Revenue - Total Cost
    ROUND(m.NetRevenue - m.TotalCost, 2) AS GrossProfit,
    -- Profit Margin % = Gross Profit / Net Revenue (only if Net Revenue > 0)
    CASE WHEN m.NetRevenue > 0
         THEN ROUND((m.NetRevenue - m.TotalCost) / m.NetRevenue, 4)
         END AS ProfitMarginPct
FROM (
    SELECT
        p.*,
        -- Gross Revenue = Quantity x Unit Price
        ROUND(p.Quantity * p.UnitPrice, 2) AS GrossRevenue,
        -- Net Revenue = Gross Revenue x (1 - DiscountPct)
        CASE WHEN p.OrderStatus = 'Completed'
             THEN ROUND(p.Quantity * p.UnitPrice * (1 - p.DiscountPct), 2)
             ELSE 0 END AS NetRevenue,
        -- Product Cost = Quantity x Unit Cost
        CASE WHEN p.OrderStatus = 'Completed'
             THEN ROUND(p.Quantity * p.UnitCost, 2)
             ELSE 0 END AS ProductCost,
        -- Total Cost = Product Cost + Shipping Cost
        CASE WHEN p.OrderStatus = 'Completed'
             THEN ROUND(p.Quantity * p.UnitCost + p.ShippingCost, 2)
             ELSE 0 END AS TotalCost,
        -- 1 if the order was returned
        CASE WHEN p.OrderStatus = 'Returned' THEN 1 ELSE 0 END AS ReturnFlag,
        -- 1 if delivered within the promised days
        CASE WHEN p.DeliveryDays IS NULL OR p.PromisedDays IS NULL THEN NULL
             WHEN p.DeliveryDays <= p.PromisedDays THEN 1
             ELSE 0 END AS OnTimeFlag,
        YEAR(p.OrderDate)    AS OrderYear,
        QUARTER(p.OrderDate) AS OrderQuarter,
        MONTH(p.OrderDate)   AS OrderMonth
    FROM prepared_orders p
) m;

-- Check: revenue and costs should only show under Completed
SELECT OrderStatus,
       COUNT(*)          AS Orders,
       SUM(GrossRevenue) AS GrossRevenue,
       SUM(NetRevenue)   AS NetRevenue,
       SUM(TotalCost)    AS TotalCost,
       SUM(GrossProfit)  AS GrossProfit
FROM order_metrics
GROUP BY OrderStatus;

/* ================================================================
   TASK 5 - CALCULATE AND VALIDATE 6 KPIs

   Counting conventions:
   - Financial metrics come from Task 4 order_metrics and recognize
     Completed orders only. AOV: recognized revenue / Completed orders.
   - Return Rate: Returned orders / (Completed + Returned orders).
   - Delivery: non-cancelled Online/Marketplace orders with positive
     promised days and non-null delivery days; Store has 0/0 day
     values, which represent no comparable delivery service.
   - Invalid OrderDate rows are included in overall results, but
     cannot be allocated to a YearMonth.
   - ProductCategory NULL is retained as 'Unknown' for reporting;
     there is no matching product-category target for such rows.
   ================================================================ */
-- Common denominators/flags are defined ONCE for every report.
CREATE OR REPLACE VIEW task5_kpi_base AS
SELECT
    m.*,
    CASE WHEN OrderStatus = 'Completed' THEN 1 ELSE 0 END AS CompletedOrder,
    CASE WHEN OrderStatus IN ('Completed', 'Returned') THEN 1 ELSE 0 END AS ReturnEligible,
    CASE WHEN OrderStatus <> 'Cancelled'
              AND SalesChannel IN ('Online', 'Marketplace')
              AND DeliveryDays IS NOT NULL
              AND PromisedDays IS NOT NULL AND PromisedDays > 0
         THEN 1 ELSE 0 END AS DeliveryEligible
FROM order_metrics m;

-- 1. Overall: six KPIs with transparent counts used as denominators.
SELECT
    COUNT(*) AS TotalOrders,
    SUM(CompletedOrder) AS CompletedOrders,
    SUM(ReturnFlag) AS ReturnedOrders,
    SUM(ReturnEligible) AS ReturnEligibleOrders,
    SUM(DeliveryEligible) AS EligibleDeliveries,
    SUM(CASE WHEN DeliveryEligible = 1 AND OnTimeFlag = 1 THEN 1 ELSE 0 END) AS OnTimeDeliveries,
    ROUND(SUM(NetRevenue), 2) AS NetRevenue,
    ROUND(SUM(GrossProfit), 2) AS GrossProfit,
    ROUND(100.0 * SUM(GrossProfit)/NULLIF(SUM(CASE WHEN IncludeInMarginKPI = 1 THEN NetRevenue END),0), 2) AS ProfitMarginPct,
    ROUND(SUM(NetRevenue)/NULLIF(SUM(CASE WHEN CompletedOrder = 1 AND IncludeInKPI = 1 THEN 1 ELSE 0 END),0), 2) AS AverageOrderValue,
    ROUND(100.0 * SUM(ReturnFlag)/NULLIF(SUM(ReturnEligible),0), 2) AS ReturnRatePct,
    ROUND(100.0 * SUM(CASE WHEN DeliveryEligible = 1 AND OnTimeFlag = 1 THEN 1 ELSE 0 END)
                    /NULLIF(SUM(DeliveryEligible),0), 2) AS OnTimeDeliveryRatePct
FROM task5_kpi_base;

-- 2. One reusable breakdown covering all five assignment dimensions.
CREATE OR REPLACE VIEW task5_kpi_breakdown AS
SELECT 'Month' AS DimensionType, COALESCE(YearMonth,'Unknown') AS DimensionValue,
       OrderID, CompletedOrder, ReturnFlag, ReturnEligible, DeliveryEligible,
       OnTimeFlag, NetRevenue, GrossProfit, IncludeInKPI, IncludeInMarginKPI
FROM task5_kpi_base
UNION ALL
SELECT 'Category', COALESCE(ProductCategory,'Unknown'),
       OrderID, CompletedOrder, ReturnFlag, ReturnEligible, DeliveryEligible,
       OnTimeFlag, NetRevenue, GrossProfit, IncludeInKPI, IncludeInMarginKPI
FROM task5_kpi_base
UNION ALL
SELECT 'Province', COALESCE(Province,'Unknown'),
       OrderID, CompletedOrder, ReturnFlag, ReturnEligible, DeliveryEligible,
       OnTimeFlag, NetRevenue, GrossProfit, IncludeInKPI, IncludeInMarginKPI
FROM task5_kpi_base
UNION ALL
SELECT 'Sales Channel', COALESCE(SalesChannel,'Unknown'),
       OrderID, CompletedOrder, ReturnFlag, ReturnEligible, DeliveryEligible,
       OnTimeFlag, NetRevenue, GrossProfit, IncludeInKPI, IncludeInMarginKPI
FROM task5_kpi_base
UNION ALL
SELECT 'Customer Segment', COALESCE(CustomerSegment,'Unknown'),
       OrderID, CompletedOrder, ReturnFlag, ReturnEligible, DeliveryEligible,
       OnTimeFlag, NetRevenue, GrossProfit, IncludeInKPI, IncludeInMarginKPI
FROM task5_kpi_base;

SELECT
    DimensionType, DimensionValue,
    COUNT(DISTINCT OrderID) AS TotalOrders,
    ROUND(SUM(NetRevenue),2) AS NetRevenue,
    ROUND(SUM(GrossProfit),2) AS GrossProfit,
    ROUND(100.0*SUM(GrossProfit)/NULLIF(SUM(CASE WHEN IncludeInMarginKPI = 1 THEN NetRevenue END),0),2) AS ProfitMarginPct,
    ROUND(SUM(NetRevenue)/NULLIF(SUM(CASE WHEN CompletedOrder = 1 AND IncludeInKPI = 1 THEN 1 ELSE 0 END),0),2) AS AverageOrderValue,
    ROUND(100.0*SUM(ReturnFlag)/NULLIF(SUM(ReturnEligible),0),2) AS ReturnRatePct,
    ROUND(100.0*SUM(CASE WHEN DeliveryEligible=1 AND OnTimeFlag=1 THEN 1 ELSE 0 END)
                  /NULLIF(SUM(DeliveryEligible),0),2) AS OnTimeDeliveryRatePct
FROM task5_kpi_breakdown
GROUP BY DimensionType, DimensionValue
ORDER BY DimensionType, DimensionValue;

-- 3. Monthly-by-category actuals versus FOUR approved targets.
-- Note: category revenue for NULL products is not assignable to a target.
WITH actual AS (
  SELECT YearMonth, ProductCategory AS Category,
         SUM(NetRevenue) AS NetRevenue,
         SUM(GrossProfit) AS GrossProfit,
         SUM(ReturnFlag) AS ReturnedOrders,
         SUM(ReturnEligible) AS ReturnEligibleOrders,
         SUM(DeliveryEligible) AS EligibleDeliveries,
         SUM(CASE WHEN DeliveryEligible=1 AND OnTimeFlag=1 THEN 1 ELSE 0 END) AS OnTimeDeliveries
  FROM task5_kpi_base
  WHERE YearMonth IS NOT NULL AND ProductCategory IS NOT NULL
  GROUP BY YearMonth, ProductCategory
)
SELECT
  t.YearMonth, t.Category,
  ROUND(COALESCE(a.NetRevenue,0),2) AS ActualRevenue,
  t.RevenueTarget,
  ROUND(COALESCE(a.NetRevenue,0)-t.RevenueTarget,2) AS RevenueGap,
  ROUND(100.0*a.GrossProfit/NULLIF(a.NetRevenue,0),2) AS ActualProfitMarginPct,
  ROUND(100*t.ProfitMarginTargetPct,2) AS ProfitMarginTargetPct,
  ROUND(100.0*a.ReturnedOrders/NULLIF(a.ReturnEligibleOrders,0),2) AS ActualReturnRatePct,
  ROUND(100*t.ReturnRateTargetPct,2) AS ReturnRateTargetPct,
  ROUND(100.0*a.OnTimeDeliveries/NULLIF(a.EligibleDeliveries,0),2) AS ActualOnTimeDeliveryRatePct,
  ROUND(100*t.OnTimeDeliveryTargetPct,2) AS OnTimeDeliveryTargetPct
FROM clean_monthly_targets t
LEFT JOIN actual a ON a.YearMonth=t.YearMonth AND a.Category=t.Category
ORDER BY t.YearMonth,t.Category;

-- 4. Validation #1: no duplicate IDs, and join preserved the row count.
SELECT
  (SELECT COUNT(*) FROM clean_orders) AS CleanOrders,
  (SELECT COUNT(*) FROM order_metrics) AS MetricRows,
  (SELECT COUNT(*)-COUNT(DISTINCT OrderID) FROM order_metrics) AS DuplicateOrderIDs;

-- 5. Validation #2: profit must reconcile to revenue minus costs.
SELECT
  ROUND(SUM(NetRevenue),2) AS TotalRevenue,
  ROUND(SUM(TotalCost),2) AS TotalCost,
  ROUND(SUM(GrossProfit),2) AS ReportedGrossProfit,
  ROUND(SUM(NetRevenue)-SUM(TotalCost)-SUM(GrossProfit),2) AS ReconciliationDifference
FROM task5_kpi_base;

-- 6. Validation #3: delivery numerator and denominator; Store excluded.
SELECT
  SalesChannel,
  SUM(DeliveryEligible) AS EligibleDeliveries,
  SUM(CASE WHEN DeliveryEligible=1 AND OnTimeFlag=1 THEN 1 ELSE 0 END) AS OnTimeDeliveries,
  ROUND(100.0*SUM(CASE WHEN DeliveryEligible=1 AND OnTimeFlag=1 THEN 1 ELSE 0 END)
             /NULLIF(SUM(DeliveryEligible),0),2) AS DeliveryRatePct
FROM task5_kpi_base
GROUP BY SalesChannel
ORDER BY SalesChannel;

-- 7. Additional data-quality validation: rows without month/category mapping.
SELECT
    SUM(CASE WHEN OrderDate IS NULL THEN 1 ELSE 0 END) AS MissingOrderDates,
    SUM(CASE WHEN ProductCategory IS NULL AND YearMonth IS NOT NULL THEN 1 ELSE 0 END) AS MonthlyRowsMissingCategory,
    ROUND(SUM(CASE WHEN ProductCategory IS NULL AND YearMonth IS NOT NULL
                   THEN COALESCE(NetRevenue,0) ELSE 0 END),2) AS UnallocatedCategoryRevenue
FROM task5_kpi_base;

/* TASK 5 - FINANCIAL RECONCILIATION CHECK */

SELECT
    CASE
        WHEN ProductCategory IS NULL
        THEN 'Unknown Product'
        ELSE 'Known Product'
    END AS ProductGroup,
    COUNT(*) AS TotalOrders,
    ROUND(SUM(NetRevenue), 2) AS NetRevenue,
    ROUND(SUM(TotalCost), 2) AS TotalCost,
    ROUND(SUM(GrossProfit), 2) AS GrossProfit,
    SUM(CASE
        WHEN TotalCost IS NULL THEN 1 ELSE 0
    END) AS MissingCosts,
    SUM(CASE
        WHEN GrossProfit IS NULL THEN 1 ELSE 0
    END) AS MissingProfits
FROM order_metrics
GROUP BY
    CASE
        WHEN ProductCategory IS NULL
        THEN 'Unknown Product'
        ELSE 'Known Product'
    END;
