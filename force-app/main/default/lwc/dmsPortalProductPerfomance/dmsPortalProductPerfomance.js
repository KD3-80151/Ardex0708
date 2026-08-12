import { LightningElement, track } from 'lwc';
import ChartJS from '@salesforce/resourceUrl/LineChart';
import { loadScript } from 'lightning/platformResourceLoader';
import topPdts from '@salesforce/apex/DmsPortal_Controller.topPdts';

export default class FinancialSummary extends LightningElement {
    @track low5ChartConfiguration;
    @track top5ChartConfiguration;
    @track chartConfiguration1;
    @track pdts = [];
    @track productCount = 0;
    chart;
    chartJsInitialized = false;

    connectedCallback() {
        this.initializeChart2();
        // Line chart will be initialized in renderedCallback
        topPdts()
        .then(result => {
            if(result){
                this.pdts = result ? result : [];
                this.initialize5PdtsChart();
            }
        })
        .catch(error => {
            console.error('Error while fetching topPdts ---> ' + error);
        });
    }

    renderedCallback() {
        if (this.chartJsInitialized) {
            return;
        }
        this.chartJsInitialized = true;

        loadScript(this, ChartJS)
            .then(() => {
                this.initializeLineChart();
            })
            .catch(error => {
                console.error('ChartJS failed to load', error);
            });
    }

    initializeLineChart() {
        const canvas = this.template.querySelector('canvas');
        const ctx = canvas.getContext('2d');

        const labels = ['North', 'South', 'East', 'West'];
        const data = {
            labels: labels,
            datasets: [{
                label: 'Product Performance',
                data: [80, 45, 30, 70],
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
                plugins: {
                    title: {
                        display: true,
                        text: 'Product Performance by Region'
                    },
                    tooltip: {
                        callbacks: {
                            label: function(context) {
                                return context.parsed.y + '%';
                            }
                        }
                    }
                },
                scales: {
                    y: {
                        min: 0,
                        max: 100,
                        ticks: {
                            callback: function(value) {
                                return value + '%';
                            }
                        },
                        title: {
                            display: true,
                            text: 'Sum of Performance'
                        }
                    },
                    x: {
                        title: {
                            display: true,
                            text: 'Region'
                        },
                        ticks: {
                            maxRotation: 45,   
                            minRotation: 0
                        }
                    }
                }
            }
        };

        this.chart = new window.Chart(ctx, config);
    }

    initialize5PdtsChart() {
        const top5ChartData = this.pdts.slice(0,5).map(item => item.value);
        const top5ChartLabels = this.pdts.slice(0,5).map(item => item.key);
        this.productCount = this.pdts.length;
        const low5ChartData = this.pdts.slice(-5).map(item => item.value);
        const low5ChartLabels = this.pdts.slice(-5).map(item => item.key);
        const colorPalette = ['#3D51FF', '#EBAB0B', '#D45780', '#1ABC9C', '#9B59B6'];
        const chartColors = top5ChartLabels.map((_, i) =>
            colorPalette[i % colorPalette.length]
        );

        this.top5ChartConfiguration = {
            type: 'bar',
            data: {
                labels: top5ChartLabels,
                datasets: [
                    {
                        label: 'Record Count',
                        data: top5ChartData,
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
                        // max: 1,
                        title: { display: true, text: 'Quantity Ordered' },
                        grid: { display: false }
                    },
                    x: {
                        title: { display: true, text: 'Product Name' },
                        ticks: { autoSkip: false, maxRotation: 45, minRotation: 0 },
                        grid: { display: true }
                    }
                }
            }
        };
        this.low5ChartConfiguration = {
            type: 'bar',
            data: {
                labels: low5ChartLabels,
                datasets: [
                    {
                        label: 'Record Count',
                        data: low5ChartData,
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
                        // max: 1,
                        title: { display: true, text: 'Quantity Ordered' },
                        grid: { display: false }
                    },
                    x: {
                        title: { display: true, text: 'Product Name' },
                        ticks: { autoSkip: false, maxRotation: 45, minRotation: 0 },
                        grid: { display: true }
                    }
                }
            }
        };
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