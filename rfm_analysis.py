import pandas as pd

# 1. Load your existing CSV files
customers = pd.read_csv('customers.csv')
orders = pd.read_csv('orders.csv')

orders['order_date'] = pd.to_datetime(orders['order_date'])
customers['join_date'] = pd.to_datetime(customers['join_date'])

# Reference date = 1 day after the latest order in the dataset
snapshot_date = orders['order_date'].max() + pd.Timedelta(days=1)

# 2. Calculate Recency, Frequency, and Monetary (RFM) per customer
rfm = orders.groupby('customer_id').agg({
    'order_date': lambda x: (snapshot_date - x.max()).days,
    'order_id': 'count',
    'total_amount': 'sum'
}).reset_index()

rfm.columns = ['customer_id', 'Recency', 'Frequency', 'Monetary']

# 3. Score R, F, M from 1 to 4 using quartiles
rfm['R_Score'] = pd.qcut(rfm['Recency'], 4, labels=[4, 3, 2, 1]).astype(int)
rfm['F_Score'] = pd.qcut(rfm['Frequency'].rank(method='first'), 4, labels=[1, 2, 3, 4]).astype(int)
rfm['M_Score'] = pd.qcut(rfm['Monetary'], 4, labels=[1, 2, 3, 4]).astype(int)
rfm['RFM_Total'] = rfm['R_Score'] + rfm['F_Score'] + rfm['M_Score']

# 4. Assign Business Segments
def segment_customer(row):
    if row['R_Score'] >= 3 and row['F_Score'] >= 3 and row['M_Score'] >= 3:
        return 'Champions'
    elif row['F_Score'] >= 3 and row['R_Score'] >= 2:
        return 'Loyal Customers'
    elif row['R_Score'] <= 2 and row['F_Score'] >= 3:
        return 'At-Risk'
    elif row['R_Score'] == 1 and row['F_Score'] <= 2:
        return 'Lost'
    else:
        return 'Potential Loyalist'

rfm['Segment'] = rfm.apply(segment_customer, axis=1)

# 5. Merge customer details and save the 4th CSV for Power BI
rfm_final = pd.merge(rfm, customers[['customer_id', 'name', 'city', 'join_date']], on='customer_id', how='left')
rfm_final.to_csv('rfm_segmented_customers.csv', index=False)

print("RFM Segment Breakdown:")
print(rfm_final['Segment'].value_counts())
print("\nSuccess! Generated rfm_segmented_customers.csv")
