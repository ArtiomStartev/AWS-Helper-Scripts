# List all Aurora clusters
clusters=$(aws rds describe-db-clusters --query 'DBClusters[*].DBClusterIdentifier' --output text)

for cluster in $clusters; do
    echo "Cluster: $cluster"
    # List instances for each cluster
    aws rds describe-db-instances --query "DBInstances[?DBClusterIdentifier=='$cluster'].{DBInstanceIdentifier:DBInstanceIdentifier, DBInstanceStatus:DBInstanceStatus, Engine:Engine}" --output table
done
