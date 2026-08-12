import { LightningElement, track, api } from 'lwc';
import ChartJS from '@salesforce/resourceUrl/ChartJS';
import { loadScript } from 'lightning/platformResourceLoader';

export default class DmsPortalPaymentsAndFinancial extends LightningElement {
    @track chartInitialized = false;
    @track chartData;
    @track metrics = [];

    _loggedAccount;
    _invoicesList;

    @api loggedUser;

    @api 
    get loggedAccount() {
        return this._loggedAccount;
    }
    set loggedAccount(value) {
        this._loggedAccount = value;
        this.updateData();
    }

    @api 
    get invoicesList() {
        return this._invoicesList;
    }
    set invoicesList(value) {
        this._invoicesList = value;
        this.updateData();
    }

    updateData() {
        if (!this._loggedAccount || !this._invoicesList) return;

        this.prepareMetrics();
        this.prepareChartData();
    }

    prepareMetrics() {
        const creditLimit = this._loggedAccount.Credit_Limit__c || 0;
        const availableLimit = this._loggedAccount.Available_Limit__c || 0;

        const utilizationRate = creditLimit
            ? `${(((creditLimit - availableLimit) / creditLimit) * 100).toFixed(2)}%`
            : '0%';

        const totalOutstanding = this.formatNumber(availableLimit);

        this.metrics = [
            { id: 1, value: utilizationRate, label: 'Credit Utilization Rate' },
            { id: 2, value: totalOutstanding, label: 'Total Outstanding Balance' }
            // { id: 3, value: '2.5 M', label: 'Cash Flow Projection' }, // Placeholder
            // { id: 4, value: '28', label: 'Average Payment Cycle' }    // Placeholder
        ];
    }

    prepareChartData() {
        const counts = {};
        const colorPalette = ['#3D51FF', '#EBAB0B', '#D45780', '#1ABC9C', '#9B59B6'];

        this._invoicesList.forEach(invoice => {
            const type = invoice.Payment_method__c || 'Unknown';
            counts[type] = (counts[type] || 0) + 1;
        });

        const total = Object.values(counts).reduce((sum, c) => sum + c, 0);

        const labels = Object.keys(counts);
        const percentages = labels.map(type =>
            ((counts[type] / total) * 100).toFixed(2)
        );

        const backgroundColors = labels.map((_, i) =>
            colorPalette[i % colorPalette.length]
        );

        this.chartData = {
            labels,
            datasets: [{
                data: percentages,
                backgroundColor: backgroundColors,
                barThickness: 60
            }]
        };
    }

    formatNumber(num) {
        if (num >= 1e7) return (num / 1e7).toFixed(1) + ' Cr';
        if (num >= 1e5) return (num / 1e5).toFixed(1) + ' Lakh';
        if (num >= 1e3) return (num / 1e3).toFixed(0) + ' K';
        return num.toFixed(0);
    }

    renderedCallback() {
        if (this.chartInitialized || !this.chartData) return;
        this.chartInitialized = true;

        loadScript(this, ChartJS)
            .then(() => {
                const ctx = this.template.querySelector('canvas').getContext('2d');
                new window.Chart(ctx, {
                    type: 'bar',
                    data: this.chartData,
                    options: {
                        plugins: {
                            legend: { display: false },
                            tooltip: {
                                callbacks: {
                                    label: context => `${context.parsed.y}%`
                                }
                            }
                        },
                        scales: {
                            y: {
                                beginAtZero: true,
                                max: 100,
                                ticks: {
                                    callback: value => `${value}%`
                                },
                                title: {
                                    display: true,
                                    text: 'Sum of Payment Percentage',
                                    color: '#374151',
                                    font: {
                                        size: 14,
                                        weight: 'bold'
                                    }
                                }
                            },
                            x: {
                                title: {
                                    display: true,
                                    text: 'Payment Type',
                                    color: '#444',
                                    font: {
                                        size: 14,
                                        weight: 'bold'
                                    }
                                }
                            }
                        }
                    }
                });
            })
            .catch(error => console.error('Error loading Chart.js', error));
    }
}