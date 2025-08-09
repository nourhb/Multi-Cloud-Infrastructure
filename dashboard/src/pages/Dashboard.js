import React from 'react';
import { useQuery } from 'react-query';
import { 
  CloudIcon, 
  ServerIcon, 
  CpuChipIcon, 
  ChartBarIcon,
  ExclamationTriangleIcon,
  CheckCircleIcon
} from '@heroicons/react/24/outline';
import { motion } from 'framer-motion';
import { LineChart, Line, XAxis, YAxis, CartesianGrid, Tooltip, ResponsiveContainer, PieChart, Pie, Cell } from 'recharts';
import { format } from 'date-fns';

// Mock data for demonstration
const mockMetrics = {
  totalClusters: 12,
  totalInstances: 156,
  cpuUtilization: 68,
  memoryUtilization: 72,
  costSavings: 23.5,
  uptime: 99.8,
  activeWorkloads: 89,
  failedWorkloads: 2
};

const mockChartData = [
  { time: '00:00', cpu: 45, memory: 60, cost: 120 },
  { time: '04:00', cpu: 52, memory: 65, cost: 125 },
  { time: '08:00', cpu: 78, memory: 80, cost: 180 },
  { time: '12:00', cpu: 85, memory: 85, cost: 200 },
  { time: '16:00', cpu: 72, memory: 75, cost: 160 },
  { time: '20:00', cpu: 58, memory: 68, cost: 140 },
  { time: '24:00', cpu: 48, memory: 62, cost: 130 },
];

const mockCloudDistribution = [
  { name: 'AWS', value: 45, color: '#FF9900' },
  { name: 'Azure', value: 35, color: '#0078D4' },
  { name: 'GCP', value: 20, color: '#4285F4' },
];

const mockAlerts = [
  { id: 1, severity: 'warning', message: 'High CPU usage detected in us-east-1', time: '2 min ago' },
  { id: 2, severity: 'info', message: 'Workload migration completed successfully', time: '5 min ago' },
  { id: 3, severity: 'error', message: 'Pod restart required in production cluster', time: '10 min ago' },
];

function Dashboard() {
  const { data: metrics, isLoading } = useQuery('dashboard-metrics', () => {
    // In a real app, this would fetch from your API
    return new Promise(resolve => setTimeout(() => resolve(mockMetrics), 1000));
  });

  const StatCard = ({ title, value, icon: Icon, color, change }) => (
    <motion.div
      initial={{ opacity: 0, y: 20 }}
      animate={{ opacity: 1, y: 0 }}
      transition={{ duration: 0.5 }}
      className="bg-white rounded-lg shadow-sm p-6 border border-gray-200"
    >
      <div className="flex items-center justify-between">
        <div>
          <p className="text-sm font-medium text-gray-600">{title}</p>
          <p className="text-2xl font-bold text-gray-900">{value}</p>
          {change && (
            <p className={`text-sm ${change > 0 ? 'text-green-600' : 'text-red-600'}`}>
              {change > 0 ? '+' : ''}{change}% from last hour
            </p>
          )}
        </div>
        <div className={`p-3 rounded-full ${color}`}>
          <Icon className="h-6 w-6 text-white" />
        </div>
      </div>
    </motion.div>
  );

  const AlertCard = ({ alert }) => {
    const severityColors = {
      error: 'text-red-600 bg-red-50 border-red-200',
      warning: 'text-yellow-600 bg-yellow-50 border-yellow-200',
      info: 'text-blue-600 bg-blue-50 border-blue-200',
    };

    const severityIcons = {
      error: ExclamationTriangleIcon,
      warning: ExclamationTriangleIcon,
      info: CheckCircleIcon,
    };

    const Icon = severityIcons[alert.severity];

    return (
      <div className={`p-4 rounded-lg border ${severityColors[alert.severity]}`}>
        <div className="flex items-start">
          <Icon className="h-5 w-5 mt-0.5 mr-3" />
          <div className="flex-1">
            <p className="text-sm font-medium">{alert.message}</p>
            <p className="text-xs text-gray-500 mt-1">{alert.time}</p>
          </div>
        </div>
      </div>
    );
  };

  if (isLoading) {
    return (
      <div className="flex items-center justify-center h-full">
        <div className="animate-spin rounded-full h-32 w-32 border-b-2 border-blue-600"></div>
      </div>
    );
  }

  return (
    <div className="lg:ml-64 p-6">
      <div className="mb-8">
        <h1 className="text-3xl font-bold text-gray-900">Dashboard</h1>
        <p className="text-gray-600 mt-2">
          Multi-Cloud Infrastructure Overview - {format(new Date(), 'EEEE, MMMM do, yyyy')}
        </p>
      </div>

      {/* Stats Grid */}
      <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6 mb-8">
        <StatCard
          title="Total Clusters"
          value={metrics.totalClusters}
          icon={CloudIcon}
          color="bg-blue-500"
          change={2.1}
        />
        <StatCard
          title="Active Instances"
          value={metrics.totalInstances}
          icon={ServerIcon}
          color="bg-green-500"
          change={-1.5}
        />
        <StatCard
          title="CPU Utilization"
          value={`${metrics.cpuUtilization}%`}
          icon={CpuChipIcon}
          color="bg-purple-500"
          change={5.2}
        />
        <StatCard
          title="Cost Savings"
          value={`$${metrics.costSavings}k`}
          icon={ChartBarIcon}
          color="bg-orange-500"
          change={12.3}
        />
      </div>

      {/* Charts Section */}
      <div className="grid grid-cols-1 lg:grid-cols-3 gap-6 mb-8">
        {/* Resource Usage Chart */}
        <div className="lg:col-span-2 bg-white rounded-lg shadow-sm p-6 border border-gray-200">
          <h3 className="text-lg font-semibold text-gray-900 mb-4">Resource Usage (24h)</h3>
          <ResponsiveContainer width="100%" height={300}>
            <LineChart data={mockChartData}>
              <CartesianGrid strokeDasharray="3 3" />
              <XAxis dataKey="time" />
              <YAxis />
              <Tooltip />
              <Line type="monotone" dataKey="cpu" stroke="#3B82F6" strokeWidth={2} />
              <Line type="monotone" dataKey="memory" stroke="#10B981" strokeWidth={2} />
            </LineChart>
          </ResponsiveContainer>
        </div>

        {/* Cloud Distribution */}
        <div className="bg-white rounded-lg shadow-sm p-6 border border-gray-200">
          <h3 className="text-lg font-semibold text-gray-900 mb-4">Cloud Distribution</h3>
          <ResponsiveContainer width="100%" height={300}>
            <PieChart>
              <Pie
                data={mockCloudDistribution}
                cx="50%"
                cy="50%"
                innerRadius={60}
                outerRadius={100}
                paddingAngle={5}
                dataKey="value"
              >
                {mockCloudDistribution.map((entry, index) => (
                  <Cell key={`cell-${index}`} fill={entry.color} />
                ))}
              </Pie>
              <Tooltip />
            </PieChart>
          </ResponsiveContainer>
          <div className="mt-4 space-y-2">
            {mockCloudDistribution.map((cloud) => (
              <div key={cloud.name} className="flex items-center justify-between">
                <div className="flex items-center">
                  <div 
                    className="w-3 h-3 rounded-full mr-2" 
                    style={{ backgroundColor: cloud.color }}
                  />
                  <span className="text-sm text-gray-600">{cloud.name}</span>
                </div>
                <span className="text-sm font-medium">{cloud.value}%</span>
              </div>
            ))}
          </div>
        </div>
      </div>

      {/* Alerts and Status */}
      <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
        {/* Recent Alerts */}
        <div className="bg-white rounded-lg shadow-sm p-6 border border-gray-200">
          <h3 className="text-lg font-semibold text-gray-900 mb-4">Recent Alerts</h3>
          <div className="space-y-3">
            {mockAlerts.map((alert) => (
              <AlertCard key={alert.id} alert={alert} />
            ))}
          </div>
        </div>

        {/* System Status */}
        <div className="bg-white rounded-lg shadow-sm p-6 border border-gray-200">
          <h3 className="text-lg font-semibold text-gray-900 mb-4">System Status</h3>
          <div className="space-y-4">
            <div className="flex items-center justify-between">
              <span className="text-sm text-gray-600">Overall Uptime</span>
              <span className="text-sm font-medium text-green-600">{metrics.uptime}%</span>
            </div>
            <div className="flex items-center justify-between">
              <span className="text-sm text-gray-600">Active Workloads</span>
              <span className="text-sm font-medium text-blue-600">{metrics.activeWorkloads}</span>
            </div>
            <div className="flex items-center justify-between">
              <span className="text-sm text-gray-600">Failed Workloads</span>
              <span className="text-sm font-medium text-red-600">{metrics.failedWorkloads}</span>
            </div>
            <div className="flex items-center justify-between">
              <span className="text-sm text-gray-600">Memory Utilization</span>
              <span className="text-sm font-medium text-purple-600">{metrics.memoryUtilization}%</span>
            </div>
          </div>
        </div>
      </div>
    </div>
  );
}

export default Dashboard;
