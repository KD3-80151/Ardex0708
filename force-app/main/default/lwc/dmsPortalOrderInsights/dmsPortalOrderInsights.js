import { LightningElement, track, api, wire } from 'lwc';
import ChartJS from '@salesforce/resourceUrl/ChartJS';
import { loadScript } from 'lightning/platformResourceLoader';

export default class DmsPortalOrderInsights extends LightningElement {
    @track chartInitialized = false;
    @track chartData;
    @track metrics = [];
    @track chartConfiguration1;

    @api
    get allOrders() {
        return this._allOrders;
    }
    set allOrders(value) {
        this._allOrders = value;
        this.updateData(); 
    }

    @api 
    get loggedUser() {
        return this._loggedUser;
    }
    set loggedUser(value) {
        this._loggedUser = value;
    }

    updateData() {
        if (!this.allOrders || !this._loggedUser) return;
        this.prepareMetrics();
        // this.prepareChartData();
    }

    prepareMetrics() {
        debugger;
        const orderCount = this.allOrders.filter(o => o.Status == 'Activated').length;
        const totalAmount = this.allOrders.filter(o => o.Status == 'Activated').reduce((acc, o) => acc + o.Total_Amount__c, 0);
        const totalAmountFormatted = new Intl.NumberFormat('en-US', {style: 'currency', currency: this._loggedUser.DefaultCurrencyIsoCode}).format(totalAmount / orderCount);
        this.metrics = [
            { id: 1, value: orderCount, label: 'Total Order Placed' },
            { id: 2, value: totalAmountFormatted, label: 'Average Order Value(AOV)' }
            // { id: 3, value: '85%', label: 'Order Conversion Rate' }, // Placeholder
            // { id: 4, value: '500 K', label: 'Total Revenue' }    // Placeholder
        ];
    }

    formatNumber(num) {
        if (num >= 1e7) return (num / 1e7).toFixed(1) + ' Cr';
        if (num >= 1e5) return (num / 1e5).toFixed(1) + ' Lakh';
        if (num >= 1e3) return (num / 1e3).toFixed(0) + ' K';
        return num.toFixed(0);
    }

    renderedCallback() {
        if (this.chartJsInitialized || !this.allOrders) {
            return;
        }
        this.chartJsInitialized = true;

        loadScript(this, ChartJS)
            .then(() => {
                this.initializeLineChart();
                this.initializeChart2();
            })
            .catch(error => {
                console.error('ChartJS failed to load', error);
            });
    }

    initializeLineChart() {
        const canvas = this.template.querySelector('canvas');
        const ctx = canvas.getContext('2d');
        const counts = {};
        this.allOrders.forEach(o => {
            const type = o.Order_Status_External__c || 'Unknown';
            counts[type] = (counts[type] || 0) + 1;
        });

        const labels = Object.keys(counts);
        const chartData = Object.values(counts);
        const data = {
            labels: labels,
            datasets: [{
                label: 'Order Status',
                data: chartData,
                fill: true,
                backgroundColor: 'rgba(54, 162, 235, 0.2)',
                borderColor: 'rgba(54, 162, 235, 1)',
                tension: 0.3,
                pointBackgroundColor: 'blue',
                pointRadius: 5
            }]
        };

        const config = {
            type: 'line',
            data: data,
            options: {
                maintainAspectRatio: false,
                plugins: {
                    title: {
                        display: true,
                        text: 'Order By Status'
                    }
                    // tooltip: {
                    //     callbacks: {
                    //         label: function(context) {
                    //             return context.parsed.y + '%';
                    //         }
                    //     }
                    // }
                },
                scales: {
                    y: {
                        beginAtZero: true,
                        title: {
                            display: true,
                            text: 'Record Count'
                        }
                    },
                    x: {
                        title: {
                            display: true,
                            text: 'Status'
                        },
                        ticks: {
                            maxRotation: 45,   // ← ADD THIS to angle labels if they overlap
                            minRotation: 0
                        }
                    }
                }
                
            }
        };
        this.chart = new window.Chart(ctx, config);
    }

    initializeChart2() {
        const chartData = [20, 60, 75, 100];
        const chartLabels = ['Decline', 'Maturity', 'Growth', 'Introduction'];
        const chartColors = ['#3b65ff', '#f4b400', '#d86a80', '#79d3cb'];

        this.chartConfiguration1 = {
            type: 'bar',
            data: {
                labels: chartLabels,
                datasets: [
                    {
                        label: 'Sum of Product Percentage',
                        data: chartData,
                        backgroundColor: chartColors,
                        barPercentage: 0.5,
                        barThickness: 40,
                        maxBarThickness: 50,
                        minBarLength: 2
                    }
                ]
            },
            options: {
                responsive: true,
                plugins: {
                    legend: { display: false },
                    title: {
                        display: true,
                        // text: 'Product Lifecycle Tracking',
                        align: 'start',
                        font: {
                            size: 14,
                            weight: 'bold'
                        }
                    }
                },
                scales: {
                    y: {
                        beginAtZero: true,
                        max: 100,
                        title: { display: true, text: 'Sum of Product Percentage' },
                        ticks: {
                            callback: function(value) {
                                return value + '%';
                            }
                        },
                        grid: { display: false }
                    },
                    x: {
                        title: { display: true, text: 'Product Lifecycle Tracking' },
                        ticks: { autoSkip: false, maxRotation: 0, minRotation: 0 },
                        grid: { display: true }
                    }
                }
            }
        };
    }
}