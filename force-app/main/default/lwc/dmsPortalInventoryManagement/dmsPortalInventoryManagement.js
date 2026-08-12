import { LightningElement } from 'lwc';
import GAUGE from '@salesforce/resourceUrl/gaugeJS';
import { loadScript } from 'lightning/platformResourceLoader';

export default class DmsInventoryManagement extends LightningElement {
    chartInitialized = false;

    metrics = [
        { id: 1, value: '20%', label: 'Inventory Aging' },
        { id: 2, value: '98%', label: 'Vendor Performance Metrics' },
        { id: 3, value: 'INR 20K', label: 'Dead Stock Value' },
        { id: 4, value: '12%', label: 'Stock-Out Rate' }
    ];

    renderedCallback() {
        if (this.chartInitialized) return;
        this.chartInitialized = true;

        loadScript(this, GAUGE)
            .then(() => {
                this.initializeGauges();
            })
            .catch(error => {
                console.error('Error loading Gauge.js:', error);
            });
    }

    initializeGauges() {
        const canvases = this.template.querySelectorAll('.gauge-canvas');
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

        if (canvases.length > 0) {
            const gauge1 = new window.Gauge(canvases[0]).setOptions(opts);
            gauge1.maxValue = 100;
            gauge1.setMinValue(0);
            gauge1.animationSpeed = 32;
            gauge1.set(95);
        }

        if (canvases.length > 1) {
            const gauge2 = new window.Gauge(canvases[1]).setOptions(opts);
            gauge2.maxValue = 100;
            gauge2.setMinValue(0);
            gauge2.animationSpeed = 32;
            gauge2.set(5);
        }
    }
}