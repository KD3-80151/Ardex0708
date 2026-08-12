import { LightningElement, track, api } from 'lwc';
import GAUGE from '@salesforce/resourceUrl/gaugeJS';
import ChartJS from '@salesforce/resourceUrl/LineChart';
import { loadScript } from 'lightning/platformResourceLoader';
import getCases from '@salesforce/apex/DmsPortal_Controller.getCases';

export default class DmsProtalServiceAndSupport extends LightningElement {

    chartInitialized = false;
    gaugeChart;
    lineChart;

    @api
    get loggedAccount() {
        return this._loggedAccount;
    }
    set loggedAccount(value) {
        if(value) {
            this._loggedAccount = value;
            this.loadCases();
        }
    }

    @track chartConfiguration;
    @track cases = [];
    @track productCount = 0;
    @track TotalOpenCases = 0;

    renderedCallback() {
        if (this.chartInitialized) return;
        this.chartInitialized = true;

        Promise.all([
            loadScript(this, GAUGE),
            loadScript(this, ChartJS)
        ])
            .then(() => {
                this.initializeGauge();
                this.initializeBarChart();
            })
            .catch(error => {
                console.error('Error loading libraries:', error);
            });
    }

    loadCases() {
        getCases({accId: this.loggedAccount.Id})
        .then(result => {
            this.cases = result.sort(
                (a, b) => new Date(a.CreatedDate).getTime() - new Date(b.CreatedDate).getTime()
            );
            this.productCount = result.filter(x => x.Status == 'Closed').length;
            this.TotalOpenCases = result.filter(x => (x.Status != 'Closed' && x.Status != 'Rejected')).length;
            this.initializeLineChart();
        })
    }

    initializeGauge() {
        const canvas = this.template.querySelector('.gauge-canvas');
        const opts = {
            angle: 0,
            lineWidth: 0.3,
            radiusScale: 1,
            pointer: {
                length: 0.6,
                strokeWidth: 0.035,
                color: '#000000'
            },
            limitMax: false,
            limitMin: false,
            strokeColor: '#E0E0E0',
            generateGradient: true,
            highDpiSupport: true,
            staticZones: [
                { strokeStyle: "#F03E3E", min: 0, max: 30 },
                { strokeStyle: "#FFA500", min: 30, max: 70 },
                { strokeStyle: "#30B32D", min: 70, max: 100 }
            ],
            staticLabels: {
                font: "10px sans-serif",
                labels: [0, 25, 50, 75, 100],
                color: "#000000",
                fractionDigits: 0
            }
        };

        this.gaugeChart = new window.Gauge(canvas).setOptions(opts);
        this.gaugeChart.maxValue = 100;
        this.gaugeChart.setMinValue(0);
        this.gaugeChart.animationSpeed = 32;
        this.gaugeChart.set(95);
    }

    initializeLineChart() {
        const canvas = this.template.querySelector('.line-chart');
        const ctx = canvas.getContext('2d');
        const monthCounts = {};
        this.cases.forEach(c => {
            const date = new Date(c.CreatedDate);
            const monthYear = date.toLocaleString('default', { month: 'long', year: 'numeric' });
            if (monthCounts[monthYear]) {
                monthCounts[monthYear]++;
            } else {
                monthCounts[monthYear] = 1;
            }
        });
        const label = Object.keys(monthCounts);
        const lineChartData = Object.values(monthCounts);

        const data = {
            labels: label,
            datasets: [{
                label: 'Trend of Cases Created',
                data: lineChartData,
                fill: true,
                backgroundColor: 'rgba(54, 162, 235, 0.2)',
                borderColor: 'rgba(54, 162, 235, 1)',
                tension: 0.3,
                pointBackgroundColor: 'rgba(54, 162, 235, 1)',
                pointBorderColor: '#fff',
                pointHoverBackgroundColor: '#fff',
                pointHoverBorderColor: 'rgba(54, 162, 235, 1)'
            }]
        };

        const config = {
            type: 'line',
            data: data,
            options: {
                plugins: {
                    legend: { display: false },
                    title: {
                        display: true,
                        text: 'Trend of Cases Created'
                    }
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
                            text: 'Opened Month'
                        }
                    }
                }
            }
        };

        this.lineChart = new window.Chart(ctx, config);
    }

    initializeBarChart() {
        this.chartConfiguration = {
            type: 'bar',
            data: {
                labels: [
                    '-', 
                    'Phone', 
                    'Web', 
                    'Email', 
                    'Sandeep Kumar', 
                    'Anamika', 
                    'DirectHaul.', 
                    'DY PATIL COLLEGE OF E..', 
                    'Glenmark...'
                ],
                datasets: [
                    {
                        label: 'Record Count',
                        data: [8, 7, 2, 1, 3, 1, 3, 5, 2],
                        backgroundColor: [
                            '#3b65ff',
                            '#f4b400',
                            '#d86a80',
                            '#79d3cb',
                            '#f4b400',
                            '#f4b400',
                            '#f4b400',
                            '#f4b400',
                            '#d86a80'
                        ],
                        barPercentage: 0.5,
                        barThickness: 40,
                        maxBarThickness: 50
                    }
                ]
            },
            options: {
                responsive: true,
                plugins: {
                    legend: { display: false },
                    title: {
                        display: true,
                        text: 'Open Cases by Channel',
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
                        max: 10,
                        title: {
                            display: true,
                            text: 'Record Count'
                        },
                        grid: { display: false }
                    },
                    x: {
                        title: {
                            display: true,
                            text: 'Account Name'
                        },
                        ticks: {
                            autoSkip: false,
                            maxRotation: 45
                        }
                    }
                }
            }
        };
    }
}